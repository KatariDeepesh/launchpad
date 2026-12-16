from typing import Annotated

from fastapi import Depends, FastAPI, HTTPException, Response
from sqlalchemy import select
from sqlalchemy.orm import Session

from app import cache, models, schemas
from app.database import Base, engine, get_db
from app.metrics import CACHE_LOOKUPS, setup_metrics

Base.metadata.create_all(bind=engine)  # create the table if it doesn't exist

DbSession = Annotated[Session, Depends(get_db)]

app = FastAPI(title="LaunchPad Notes API")
setup_metrics(app)


@app.get("/health")
def health():
    return {"status": "ok"}


@app.post("/notes", response_model=schemas.NoteRead, status_code=201)
def create_note(note: schemas.NoteCreate, db: DbSession):
    db_note = models.Note(**note.model_dump())
    db.add(db_note)
    db.commit()
    db.refresh(db_note)
    cache.invalidate_notes_list()
    return db_note


@app.get("/notes", response_model=list[schemas.NoteRead])
def list_notes(db: DbSession, response: Response):
    cached = cache.get_notes_list()
    if cached is not None:
        response.headers["X-Cache"] = "HIT"
        CACHE_LOOKUPS.labels("hit").inc()
        return cached

    notes = db.scalars(select(models.Note)).all()
    data = [schemas.NoteRead.model_validate(n).model_dump(mode="json") for n in notes]
    cache.set_notes_list(data)
    response.headers["X-Cache"] = "MISS"
    CACHE_LOOKUPS.labels("miss").inc()
    return data


@app.get("/notes/{note_id}", response_model=schemas.NoteRead)
def get_note(note_id: int, db: DbSession):
    note = db.get(models.Note, note_id)
    if note is None:
        raise HTTPException(status_code=404, detail="Note not found")
    return note


@app.patch("/notes/{note_id}", response_model=schemas.NoteRead)
def update_note(note_id: int, changes: schemas.NoteUpdate, db: DbSession):
    note = db.get(models.Note, note_id)
    if note is None:
        raise HTTPException(status_code=404, detail="Note not found")
    for field, value in changes.model_dump(exclude_unset=True).items():
        setattr(note, field, value)
    db.commit()
    db.refresh(note)
    cache.invalidate_notes_list()
    return note


@app.delete("/notes/{note_id}", status_code=204)
def delete_note(note_id: int, db: DbSession):
    note = db.get(models.Note, note_id)
    if note is None:
        raise HTTPException(status_code=404, detail="Note not found")
    db.delete(note)
    db.commit()
    cache.invalidate_notes_list()
    return Response(status_code=204)
