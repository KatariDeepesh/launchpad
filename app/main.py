from fastapi import FastAPI

app = FastAPI(title="LaunchPad Notes API")


@app.get("/health")
def health():
    return {"status": "ok"}