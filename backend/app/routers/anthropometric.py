from fastapi import APIRouter, Depends, HTTPException, status
from firebase_admin import firestore

from app.routers.auth import get_db
from app.schemas.anthropometric import (
    AnthropometricCreateRequest,
    AnthropometricUpdateRequest,
    calculate_bmi,
)
from app.services.auth_service import AuthenticatedUser, get_current_firebase_user

router = APIRouter(prefix="/api/anthropometric", tags=["Anthropometric"])

COLLECTION = "anthropometric_profiles"


def _serialize_doc(doc_id: str, data: dict) -> dict:
    return {
        "id": doc_id,
        "uid": data.get("uid", ""),
        "athlete_name": data.get("athlete_name", ""),
        "age": data.get("age"),
        "gender": data.get("gender", ""),
        "height_cm": data.get("height_cm"),
        "weight_kg": data.get("weight_kg"),
        "bmi": data.get("bmi"),
        "sitting_height_cm": data.get("sitting_height_cm"),
        "arm_span_cm": data.get("arm_span_cm"),
        "arm_length_cm": data.get("arm_length_cm"),
        "leg_length_cm": data.get("leg_length_cm"),
        "chest_circumference_cm": data.get("chest_circumference_cm"),
        "waist_circumference_cm": data.get("waist_circumference_cm"),
        "hip_circumference_cm": data.get("hip_circumference_cm"),
        "thigh_circumference_cm": data.get("thigh_circumference_cm"),
        "calf_circumference_cm": data.get("calf_circumference_cm"),
        "biceps_circumference_cm": data.get("biceps_circumference_cm"),
        "forearm_circumference_cm": data.get("forearm_circumference_cm"),
        "is_draft": bool(data.get("is_draft", False)),
        "updated_at": str(data.get("updated_at")) if data.get("updated_at") else None,
    }


@router.post("", status_code=status.HTTP_201_CREATED)
def create_anthropometric_profile(
    payload: AnthropometricCreateRequest,
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    bmi = calculate_bmi(payload.weight_kg, payload.height_cm)
    doc_data = {
        "uid": current_user.uid,
        "athlete_name": payload.athlete_name.strip(),
        "age": payload.age,
        "gender": payload.gender,
        "height_cm": payload.height_cm,
        "weight_kg": payload.weight_kg,
        "bmi": bmi,
        "sitting_height_cm": payload.sitting_height_cm,
        "arm_span_cm": payload.arm_span_cm,
        "arm_length_cm": payload.arm_length_cm,
        "leg_length_cm": payload.leg_length_cm,
        "chest_circumference_cm": payload.chest_circumference_cm,
        "waist_circumference_cm": payload.waist_circumference_cm,
        "hip_circumference_cm": payload.hip_circumference_cm,
        "thigh_circumference_cm": payload.thigh_circumference_cm,
        "calf_circumference_cm": payload.calf_circumference_cm,
        "biceps_circumference_cm": payload.biceps_circumference_cm,
        "forearm_circumference_cm": payload.forearm_circumference_cm,
        "is_draft": payload.is_draft,
        "created_at": firestore.SERVER_TIMESTAMP,
        "updated_at": firestore.SERVER_TIMESTAMP,
    }
    doc_ref = db.collection(COLLECTION).document()
    doc_ref.set(doc_data)
    return {
        "success": True,
        "message": "Anthropometric profile saved",
        "data": _serialize_doc(doc_ref.id, doc_data),
    }


@router.get("")
def get_latest_anthropometric_profile(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    docs = (
        db.collection(COLLECTION)
        .where("uid", "==", current_user.uid)
        .stream()
    )
    records = [_serialize_doc(d.id, d.to_dict() or {}) for d in docs]
    if not records:
        return {"success": True, "data": None}
    return {"success": True, "data": records[-1]}


@router.get("/history")
def get_anthropometric_history(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    docs = (
        db.collection(COLLECTION)
        .where("uid", "==", current_user.uid)
        .stream()
    )
    records = [_serialize_doc(d.id, d.to_dict() or {}) for d in docs]
    return {"success": True, "data": records}


@router.put("/{profile_id}")
def update_anthropometric_profile(
    profile_id: str,
    payload: AnthropometricUpdateRequest,
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    doc_ref = db.collection(COLLECTION).document(profile_id)
    snapshot = doc_ref.get()
    if not snapshot.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Anthropometric profile not found.",
        )
    existing = snapshot.to_dict() or {}
    if existing.get("uid") != current_user.uid:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to update this profile.",
        )

    updates = {k: v for k, v in payload.model_dump().items() if v is not None}
    merged = {**existing, **updates}
    if "height_cm" in merged and "weight_kg" in merged:
        updates["bmi"] = calculate_bmi(merged["weight_kg"], merged["height_cm"])
    updates["updated_at"] = firestore.SERVER_TIMESTAMP
    doc_ref.set(updates, merge=True)

    return {
        "success": True,
        "message": "Anthropometric profile updated",
        "data": _serialize_doc(profile_id, {**existing, **updates}),
    }


@router.delete("/{profile_id}")
def delete_anthropometric_profile(
    profile_id: str,
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    doc_ref = db.collection(COLLECTION).document(profile_id)
    snapshot = doc_ref.get()
    if not snapshot.exists:
        raise HTTPException(
            status_code=status.HTTP_404_NOT_FOUND,
            detail="Anthropometric profile not found.",
        )
    existing = snapshot.to_dict() or {}
    if existing.get("uid") != current_user.uid:
        raise HTTPException(
            status_code=status.HTTP_403_FORBIDDEN,
            detail="Not authorized to delete this profile.",
        )
    doc_ref.delete()
    return {"success": True, "message": "Anthropometric profile deleted"}
