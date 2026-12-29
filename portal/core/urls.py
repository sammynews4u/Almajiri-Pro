from django.urls import path
from . import views

urlpatterns = [
    path("", views.index, name="index"),
    path("logout/", views.exit_portal, name="logout"),
    path("health/", views.health, name="health"),
    path("actions/<slug:action>/", views.perform, name="perform"),
    path("<slug:role>/", views.dashboard, name="dashboard"),
]
