from django.db import connections
from django.db.utils import OperationalError
from rest_framework import status
from rest_framework.decorators import api_view, permission_classes
from rest_framework.permissions import AllowAny
from rest_framework.response import Response


@api_view(["GET"])
@permission_classes([AllowAny])
def health_check(request):
    """
    Devuelve 200 si la BD responde, 503 si no.
    Docker lo usa para marcar el contenedor como healthy/unhealthy.
    """
    db_ok = True
    try:
        connections["default"].cursor()
    except OperationalError:
        db_ok = False

    payload = {
        "status": "ok" if db_ok else "error",
        "service": "product_service",
        "database": "up" if db_ok else "down",
    }
    http_status = status.HTTP_200_OK if db_ok else status.HTTP_503_SERVICE_UNAVAILABLE
    return Response(payload, status=http_status)
