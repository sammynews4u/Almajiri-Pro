from django.urls import path

from . import mobile, views

urlpatterns = [
    path("pilot-worker.js", views.pilot_worker),
    path("api/v1/<slug:action>/", mobile.endpoint),
    path("", views.index, name="index"),
    path("logout/", views.exit_portal, name="logout"),
    path("webhooks/paystack/", views.paystack_event),
    path("health/", views.health, name="health"),
    path("actions/<slug:action>/", views.perform, name="perform"),
    path("<slug:role>/", views.dashboard, name="dashboard"),
]
