from contextlib import asynccontextmanager

from fastapi import FastAPI

from api_clinica.main import app as clinica
from api_governo.main import app as governo, banco


@asynccontextmanager
async def lifespan(app: FastAPI):
    with banco():
        pass
    yield


app = FastAPI(docs_url=None, redoc_url=None, openapi_url=None, lifespan=lifespan)
app.mount("/governo", governo)
app.mount("/", clinica)
