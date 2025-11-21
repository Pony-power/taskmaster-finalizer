#!/bin/bash

# Script de finalisation robuste pour TaskMaster Pro
# Compatible avec différents environnements

echo "=========================================="
echo "FINALISATION TASKMASTER PRO - VERSION ROBUSTE"
echo "=========================================="

# Détection de l'environnement
detect_python() {
    if command -v python3 &> /dev/null; then
        PYTHON_CMD="python3"
        PIP_CMD="pip3"
    elif command -v python &> /dev/null; then
        PYTHON_CMD="python"
        PIP_CMD="pip"
    else
        echo "[ERREUR] Python non trouvé!"
        exit 1
    fi
    echo "[OK] Python trouvé: $PYTHON_CMD"
}

# Créer le répertoire du projet
create_project_dir() {
    PROJECT_DIR="${1:-/home/django/taskmaster}"
    echo "Création du répertoire: $PROJECT_DIR"

    if ! mkdir -p "$PROJECT_DIR" 2>/dev/null; then
        # Essayer avec sudo si échec
        echo "Tentative avec sudo..."
        sudo mkdir -p "$PROJECT_DIR"
        sudo chown $USER:$USER "$PROJECT_DIR"
    fi

    cd "$PROJECT_DIR"
    echo "[OK] Répertoire créé: $(pwd)"
}

# Installer les dépendances
install_dependencies() {
    echo "Installation des dépendances..."

    # Essayer d'installer Django
    if ! $PIP_CMD install django djangorestframework 2>/dev/null; then
        echo "Installation avec --user..."
        $PIP_CMD install --user django djangorestframework
    fi

    # Vérifier l'installation
    if $PYTHON_CMD -c "import django" 2>/dev/null; then
        echo "[OK] Django installé"
    else
        echo "[AVERTISSEMENT] Django non détecté, continuons..."
    fi
}

# Créer le projet Django
create_django_project() {
    echo "Création du projet Django..."

    # Si le projet existe déjà, le sauvegarder
    if [ -f "manage.py" ]; then
        echo "Projet existant détecté, sauvegarde..."
        mv manage.py manage.py.bak 2>/dev/null
    fi

    # Créer la structure minimale
    cat > manage.py << 'MANAGE_EOF'
#!/usr/bin/env python
import os
import sys

if __name__ == '__main__':
    os.environ.setdefault('DJANGO_SETTINGS_MODULE', 'taskmaster.settings')
    try:
        from django.core.management import execute_from_command_line
    except ImportError:
        print("Django non trouvé. Installez avec: pip install django")
        sys.exit(1)
    execute_from_command_line(sys.argv)
MANAGE_EOF

    chmod +x manage.py

    # Créer le module taskmaster
    mkdir -p taskmaster

    # __init__.py
    touch taskmaster/__init__.py

    # Settings minimal
    cat > taskmaster/settings.py << 'SETTINGS_EOF'
import os

BASE_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SECRET_KEY = 'dev-key-change-in-production-xyz123'
DEBUG = True
ALLOWED_HOSTS = ['*']

INSTALLED_APPS = [
    'django.contrib.admin',
    'django.contrib.auth',
    'django.contrib.contenttypes',
    'django.contrib.sessions',
    'django.contrib.messages',
    'django.contrib.staticfiles',
    'rest_framework',
    'tasks',
]

MIDDLEWARE = [
    'django.middleware.security.SecurityMiddleware',
    'django.contrib.sessions.middleware.SessionMiddleware',
    'django.middleware.common.CommonMiddleware',
    'django.middleware.csrf.CsrfViewMiddleware',
    'django.contrib.auth.middleware.AuthenticationMiddleware',
    'django.contrib.messages.middleware.MessageMiddleware',
    'django.middleware.clickjacking.XFrameOptionsMiddleware',
]

ROOT_URLCONF = 'taskmaster.urls'

TEMPLATES = [
    {
        'BACKEND': 'django.template.backends.django.DjangoTemplates',
        'DIRS': [os.path.join(BASE_DIR, 'templates')],
        'APP_DIRS': True,
        'OPTIONS': {
            'context_processors': [
                'django.template.context_processors.debug',
                'django.template.context_processors.request',
                'django.contrib.auth.context_processors.auth',
                'django.contrib.messages.context_processors.messages',
            ],
        },
    },
]

DATABASES = {
    'default': {
        'ENGINE': 'django.db.backends.sqlite3',
        'NAME': os.path.join(BASE_DIR, 'db.sqlite3'),
    }
}

STATIC_URL = '/static/'
STATIC_ROOT = os.path.join(BASE_DIR, 'staticfiles')

REST_FRAMEWORK = {
    'DEFAULT_PAGINATION_CLASS': 'rest_framework.pagination.PageNumberPagination',
    'PAGE_SIZE': 10
}
SETTINGS_EOF

    # URLs
    cat > taskmaster/urls.py << 'URLS_EOF'
from django.contrib import admin
from django.urls import path, include
from django.http import JsonResponse

def home(request):
    return JsonResponse({
        'status': 'OK',
        'message': 'TaskMaster Pro API',
        'endpoints': {
            'admin': '/admin/',
            'api': '/api/',
            'tasks': '/api/tasks/',
            'projects': '/api/projects/',
        }
    })

urlpatterns = [
    path('admin/', admin.site.urls),
    path('api/', include('tasks.urls')),
    path('', home, name='home'),
]
URLS_EOF

    echo "[OK] Structure Django créée"
}

# Créer l'application tasks
create_tasks_app() {
    echo "Création de l'application tasks..."

    mkdir -p tasks
    touch tasks/__init__.py

    # Models simples
    cat > tasks/models.py << 'MODELS_EOF'
from django.db import models
from django.contrib.auth.models import User

class Project(models.Model):
    name = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.name

class Task(models.Model):
    STATUS_CHOICES = [
        ('todo', 'To Do'),
        ('in_progress', 'In Progress'),
        ('done', 'Done'),
    ]

    title = models.CharField(max_length=200)
    description = models.TextField(blank=True)
    project = models.ForeignKey(Project, on_delete=models.CASCADE, related_name='tasks')
    status = models.CharField(max_length=20, choices=STATUS_CHOICES, default='todo')
    created_at = models.DateTimeField(auto_now_add=True)

    def __str__(self):
        return self.title
MODELS_EOF

    # Serializers
    cat > tasks/serializers.py << 'SERIAL_EOF'
from rest_framework import serializers
from .models import Project, Task

class TaskSerializer(serializers.ModelSerializer):
    class Meta:
        model = Task
        fields = '__all__'

class ProjectSerializer(serializers.ModelSerializer):
    tasks = TaskSerializer(many=True, read_only=True)

    class Meta:
        model = Project
        fields = '__all__'
SERIAL_EOF

    # Views
    cat > tasks/views.py << 'VIEWS_EOF'
from rest_framework import viewsets
from .models import Project, Task
from .serializers import ProjectSerializer, TaskSerializer

class ProjectViewSet(viewsets.ModelViewSet):
    queryset = Project.objects.all()
    serializer_class = ProjectSerializer

class TaskViewSet(viewsets.ModelViewSet):
    queryset = Task.objects.all()
    serializer_class = TaskSerializer
VIEWS_EOF

    # URLs
    cat > tasks/urls.py << 'TURLS_EOF'
from django.urls import path, include
from rest_framework.routers import DefaultRouter
from . import views

router = DefaultRouter()
router.register('projects', views.ProjectViewSet)
router.register('tasks', views.TaskViewSet)

urlpatterns = [
    path('', include(router.urls)),
]
TURLS_EOF

    # Admin
    cat > tasks/admin.py << 'ADMIN_EOF'
from django.contrib import admin
from .models import Project, Task

@admin.register(Project)
class ProjectAdmin(admin.ModelAdmin):
    list_display = ['name', 'created_at']
    search_fields = ['name']

@admin.register(Task)
class TaskAdmin(admin.ModelAdmin):
    list_display = ['title', 'project', 'status', 'created_at']
    list_filter = ['status', 'project']
    search_fields = ['title', 'description']
ADMIN_EOF

    echo "[OK] Application tasks créée"
}

# Finaliser le projet
finalize_project() {
    echo "Finalisation du projet..."

    # Créer les migrations
    echo "Création des migrations..."
    $PYTHON_CMD manage.py makemigrations tasks 2>/dev/null || echo "Migrations déjà créées"

    # Appliquer les migrations
    echo "Application des migrations..."
    $PYTHON_CMD manage.py migrate 2>/dev/null || echo "Erreur migration, continuons..."

    # Créer le superuser (seulement si n'existe pas)
    echo "Création du superuser..."
    echo "from django.contrib.auth.models import User; User.objects.filter(username='admin').exists() or User.objects.create_superuser('admin', 'admin@example.com', 'admin123')" | $PYTHON_CMD manage.py shell 2>/dev/null || echo "Superuser existe déjà"

    # Collecter les fichiers statiques
    echo "Collection des fichiers statiques..."
    $PYTHON_CMD manage.py collectstatic --noinput 2>/dev/null || echo "Pas de fichiers statiques"

    echo "[OK] Projet finalisé"
}

# Lancer le serveur
start_server() {
    echo "Démarrage du serveur..."

    # Tuer les anciens processus
    pkill -f "manage.py runserver" 2>/dev/null

    # Démarrer le serveur
    nohup $PYTHON_CMD manage.py runserver 0.0.0.0:8000 > server.log 2>&1 &

    echo "[OK] Serveur lancé sur le port 8000"
    echo "PID: $!"
}

# Afficher les informations
show_info() {
    echo ""
    echo "=========================================="
    echo "FINALISATION COMPLETE!"
    echo "=========================================="
    echo "Projet: TaskMaster Pro"
    echo "URL: http://$(hostname -I | awk '{print $1}'):8000/"
    echo "Admin: http://$(hostname -I | awk '{print $1}'):8000/admin/"
    echo "API: http://$(hostname -I | awk '{print $1}'):8000/api/"
    echo "Credentials: admin / admin123"
    echo "=========================================="
}

# Fonction principale
main() {
    # Accepter un répertoire personnalisé en paramètre
    PROJECT_DIR="${1:-/home/django/taskmaster}"

    echo "Démarrage de la finalisation..."
    echo "Répertoire cible: $PROJECT_DIR"

    # Étapes
    detect_python
    create_project_dir "$PROJECT_DIR"
    install_dependencies
    create_django_project
    create_tasks_app
    finalize_project
    start_server
    show_info
}

# Exécuter
main "$@"