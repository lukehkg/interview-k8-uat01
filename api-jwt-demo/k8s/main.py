# Sync from api-jwt-demo/app/main.py when app code changes — used by configMapGenerator.
"""JWT API demo — Swagger at /docs. PyJWT + FastAPI."""
import os
from datetime import datetime, timedelta, timezone
import jwt
from fastapi import Depends, FastAPI, HTTPException
from fastapi.security import HTTPAuthorizationCredentials, HTTPBearer
from pydantic import BaseModel

SECRET = os.environ.get("JWT_SECRET", "demo-secret")
ALGORITHM = "HS256"
ACCESS_EXPIRE_MIN = int(os.environ.get("JWT_EXPIRE_MIN", "60"))
app = FastAPI(title="JWT API Demo", version="1.0.0")
security = HTTPBearer()

class LoginBody(BaseModel):
    username: str
    password: str

class TokenOut(BaseModel):
    access_token: str
    token_type: str = "bearer"
    expires_in: int

def create_token(sub: str):
    now = datetime.now(timezone.utc)
    exp = now + timedelta(minutes=ACCESS_EXPIRE_MIN)
    payload = {"sub": sub, "iat": int(now.timestamp()), "exp": int(exp.timestamp())}
    return jwt.encode(payload, SECRET, algorithm=ALGORITHM), ACCESS_EXPIRE_MIN * 60

def decode_token(credentials: HTTPAuthorizationCredentials):
    if credentials.scheme.lower() != "bearer":
        raise HTTPException(status_code=401, detail="Invalid scheme")
    try:
        return jwt.decode(credentials.credentials, SECRET, algorithms=[ALGORITHM])
    except jwt.ExpiredSignatureError:
        raise HTTPException(status_code=401, detail="Token expired")
    except jwt.InvalidTokenError as e:
        raise HTTPException(status_code=401, detail=str(e))

@app.get("/health")
def health():
    return {"status": "ok"}

@app.post("/auth/login", response_model=TokenOut)
def login(body: LoginBody):
    if not body.username:
        raise HTTPException(status_code=400, detail="username required")
    token, expires_in = create_token(body.username)
    return TokenOut(access_token=token, expires_in=expires_in)

@app.get("/api/me")
def me(credentials: HTTPAuthorizationCredentials = Depends(security)):
    payload = decode_token(credentials)
    return {"sub": payload.get("sub"), "message": "JWT ok"}

@app.get("/api/public")
def public():
    return {"message": "public"}
