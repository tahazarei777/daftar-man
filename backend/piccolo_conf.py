from piccolo.conf.apps import AppRegistry

from app.database import DB

APP_REGISTRY = AppRegistry(apps=["app.piccolo_app"])
