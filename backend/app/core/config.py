from pydantic import BaseModel


class Settings(BaseModel):
    app_name: str = "Geonexis x VLCC API"
    database_url: str = "postgresql+psycopg2://user:password@localhost/geonexis"
    jwt_secret: str = "CHANGE_ME_IN_ENV"
    jwt_algorithm: str = "HS256"


settings = Settings()
