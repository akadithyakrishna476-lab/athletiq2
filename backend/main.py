from fastapi import FastAPI

app = FastAPI(
    title="AthletiQ API",
    description="Backend for the AthletiQ Athletic Performance Improvement Platform",
    version="1.0.0",
)


@app.get("/")
def read_root():
    """Return a welcome message confirming the API is running."""
    return {
        "message": "Welcome to AthletiQ Backend!",
        "status": "Running successfully",
    }


@app.get("/health")
def health_check():
    """Return the health status of the backend service."""
    return {"status": "healthy"}
