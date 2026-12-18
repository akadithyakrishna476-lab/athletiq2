from fastapi import APIRouter, Depends

from app.routers.auth import get_db
from app.services.auth_service import AuthenticatedUser, get_current_firebase_user

router = APIRouter(tags=["Dashboard & Profile Completion"])


def _compute_completion(uid: str, db) -> dict:
    anthro_docs = list(
        db.collection("anthropometric_profiles").where("uid", "==", uid).stream()
    )
    fitness_docs = list(
        db.collection("fitness_assessments").where("uid", "==", uid).stream()
    )
    perf_docs = list(
        db.collection("event_performance").where("uid", "==", uid).stream()
    )

    anthro_pct = 100 if anthro_docs else 0
    fitness_categories = {
        (d.to_dict() or {}).get("category") for d in fitness_docs
    }
    fitness_categories.discard(None)
    fitness_pct = min(100, round((len(fitness_categories) / 5) * 100)) if fitness_docs else 0
    perf_pct = 100 if perf_docs else 0
    overall_pct = round((anthro_pct + fitness_pct + perf_pct) / 3)

    def _status(pct: int) -> str:
        if pct >= 100:
            return "Completed"
        if pct > 0:
            return "In Progress"
        return "Not Started"

    return {
        "anthropometric_percentage": anthro_pct,
        "anthropometric_status": _status(anthro_pct),
        "fitness_percentage": fitness_pct,
        "fitness_status": _status(fitness_pct),
        "performance_percentage": perf_pct,
        "performance_status": _status(perf_pct),
        "overall_percentage": overall_pct,
    }


@router.get("/api/profile/completion")
@router.get("/api/dashboard/profile-completion")
def get_profile_completion(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    return {"success": True, "data": _compute_completion(current_user.uid, db)}


@router.get("/api/dashboard/anthropometric-overview")
def get_anthropometric_overview(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    docs = list(
        db.collection("anthropometric_profiles")
        .where("uid", "==", current_user.uid)
        .stream()
    )
    if not docs:
        return {"success": True, "data": None}
    latest = docs[-1].to_dict() or {}
    return {
        "success": True,
        "data": {
            "id": docs[-1].id,
            "height_cm": latest.get("height_cm"),
            "weight_kg": latest.get("weight_kg"),
            "bmi": latest.get("bmi"),
            "arm_span_cm": latest.get("arm_span_cm"),
        },
    }


@router.get("/api/dashboard/fitness-overview")
def get_fitness_overview(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    docs = list(
        db.collection("fitness_assessments")
        .where("uid", "==", current_user.uid)
        .stream()
    )
    by_category: dict[str, list[dict]] = {}
    for d in docs:
        data = d.to_dict() or {}
        cat = data.get("category", "Other")
        by_category.setdefault(cat, []).append(
            {
                "id": d.id,
                "test_name": data.get("test_name"),
                "result_value": data.get("result_value"),
                "unit": data.get("unit"),
            }
        )
    return {"success": True, "data": by_category}


@router.get("/api/dashboard/performance-overview")
def get_performance_overview(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    docs = list(
        db.collection("event_performance")
        .where("uid", "==", current_user.uid)
        .stream()
    )
    if not docs:
        return {"success": True, "data": None}
    latest = docs[-1].to_dict() or {}
    return {
        "success": True,
        "data": {
            "id": docs[-1].id,
            "primary_event": latest.get("primary_event"),
            "personal_best": latest.get("personal_best"),
            "latest_performance": latest.get("latest_performance"),
            "unit": latest.get("unit", "s"),
            "competitions": latest.get("competitions", []),
        },
    }


@router.get("/api/dashboard/today-training")
def get_today_training(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    plans = list(
        db.collection("athletes")
        .document(current_user.uid)
        .collection("training_plans")
        .stream()
    )
    if not plans:
        return {"success": True, "data": None}
    latest = plans[-1].to_dict() or {}
    return {"success": True, "data": {"id": plans[-1].id, **latest}}


@router.get("/api/dashboard")
def get_dashboard(
    current_user: AuthenticatedUser = Depends(get_current_firebase_user),
    db=Depends(get_db),
):
    athlete_snap = db.collection("athletes").document(current_user.uid).get()
    athlete_data = athlete_snap.to_dict() if athlete_snap.exists else {}
    return {
        "success": True,
        "data": {
            "athlete": athlete_data,
            "completion": _compute_completion(current_user.uid, db),
        },
    }
