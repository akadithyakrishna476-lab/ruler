"""Pure mathematical and biomechanical algorithms for AthletiQ fitness tests.

All functions strictly validate inputs and never fabricate physical
measurements when calibration references are missing.
"""

import math
import statistics
from typing import Any, Optional

GRAVITY_M_S2 = 9.80665


def calculate_angle_2d(
    a: tuple[float, float],
    b: tuple[float, float],
    c: tuple[float, float],
) -> float:
    """Computes the interior angle (degrees, 0..180) at vertex B from points A, B, C."""
    bax, bay = a[0] - b[0], a[1] - b[1]
    bcx, bcy = c[0] - b[0], c[1] - b[1]

    mag_ba = math.hypot(bax, bay)
    mag_bc = math.hypot(bcx, bcy)
    if mag_ba == 0.0 or mag_bc == 0.0:
        return 0.0

    cos_theta = (bax * bcx + bay * bcy) / (mag_ba * mag_bc)
    cos_theta = max(-1.0, min(1.0, cos_theta))
    return round(math.degrees(math.acos(cos_theta)), 1)


def calculate_epley_1rm(weight_kg: float, reps: int) -> dict[str, Any]:
    """Calculates estimated 1RM using the Epley formula.

    Epley: 1RM = weight * (1 + reps / 30) for reps > 1; equals weight for reps == 1.
    """
    if weight_kg <= 0:
        raise ValueError("Weight lifted must be greater than 0 kg.")
    if reps < 1 or reps > 30:
        raise ValueError("Repetitions must be between 1 and 30.")

    if reps == 1:
        estimated = weight_kg
    else:
        estimated = weight_kg * (1.0 + (reps / 30.0))

    estimated = round(estimated, 2)
    note = (
        "Direct 1RM attempt entered. Ensure trained supervision and safety bars."
        if reps == 1
        else (
            "Submaximal estimate using the Epley formula."
            if reps <= 10
            else "Note: Epley estimates are most accurate at 10 repetitions or fewer."
        )
    )
    return {
        "formula": "Epley",
        "weight_kg": round(weight_kg, 2),
        "reps": reps,
        "estimated_1rm_kg": estimated,
        "accuracy_note": note,
        "is_submaximal": reps > 1,
    }


def calculate_vertical_jump_height(
    standing_reach_y_px: float,
    peak_reach_y_px: float,
    px_per_cm: Optional[float] = None,
) -> dict[str, Any]:
    """Calculates vertical jump height from overhead reach pixels.

    In image coordinates Y decreases upward, so displacement = standing - peak.
    Never returns cm unless a valid positive px_per_cm calibration is supplied.
    """
    pixel_delta = round(standing_reach_y_px - peak_reach_y_px, 2)
    if pixel_delta < 0:
        pixel_delta = 0.0

    if px_per_cm is not None and px_per_cm > 0:
        height_cm = round(pixel_delta / px_per_cm, 1)
        return {
            "calibrated": True,
            "jump_height_cm": height_cm,
            "pixel_displacement": pixel_delta,
            "unit": "cm",
            "message": "Calculated using calibrated vertical scale.",
        }

    return {
        "calibrated": False,
        "jump_height_cm": None,
        "pixel_displacement": pixel_delta,
        "unit": "px",
        "message": (
            "No calibration scale supplied. Provide px_per_cm (or a measured "
            "reference height in cm) for accurate centimetre output."
        ),
    }


def analyze_vertical_jump_sequence(
    observations: list[dict[str, Any]],
) -> dict[str, Any]:
    """Detects a complete jump using the most consistently visible leg."""
    if len(observations) < 12:
        return {
            "detected": False,
            "attempt_status": "incomplete",
            "reason": "Record at least 12 clear frames including standing and landing.",
        }

    def point(frame: dict[str, Any], name: str) -> Optional[tuple[float, float]]:
        landmark = frame.get("landmarks", {}).get(name)
        if not landmark:
            return None
        try:
            visibility = float(landmark.get("visibility", 0.0))
            x = float(landmark.get("x", -1.0))
            y = float(landmark.get("y", -1.0))
        except (TypeError, ValueError):
            return None
        if visibility < 0.50:
            return None
        if not (0.0 <= x <= 1.0 and 0.0 <= y <= 1.0):
            return None
        return (x, y)

    timestamps: list[float] = []
    for frame in observations:
        value = frame.get("timestamp_ms")
        if not isinstance(value, (int, float)) or not math.isfinite(value):
            return {
                "detected": False,
                "attempt_status": "invalid",
                "reason": "Video frame timestamps are missing or invalid.",
            }
        timestamps.append(float(value))

    if any(later <= earlier for earlier, later in zip(timestamps, timestamps[1:])):
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Video frame timestamps are missing or out of order.",
        }
    foot_landmarks = ("ankle", "heel", "foot_index")
    side_samples: dict[str, list[Optional[tuple[int, float, float, int]]]] = {}
    side_scores: dict[str, tuple[int, int]] = {}
    for side in ("left", "right"):
        samples: list[Optional[tuple[int, float, float, int]]] = []
        supporting_landmarks = 0
        for index, frame in enumerate(observations):
            quality = frame.get("frame_quality") or {}
            if quality.get("ok") is False:
                samples.append(None)
                continue
            ys = [
                landmark[1]
                for landmark in (
                    point(frame, f"{side}_{landmark_name}")
                    for landmark_name in foot_landmarks
                )
                if landmark is not None
            ]
            if not ys:
                samples.append(None)
                continue
            supporting_landmarks += len(ys)
            samples.append(
                (index, timestamps[index], statistics.median(ys), len(ys))
            )
        side_samples[side] = samples
        initial_samples = samples[: min(15, len(samples))]
        side_scores[side] = (
            sum(sample is not None for sample in initial_samples),
            sum(sample[3] for sample in initial_samples if sample is not None),
        )

    tracked_side = max(("left", "right"), key=lambda side: side_scores[side])
    valid = [
        sample for sample in side_samples[tracked_side] if sample is not None
    ]
    if len(valid) < 12:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Keep at least one ankle or foot visible long enough to track the jump.",
            "tracked_leg": tracked_side,
        }

    baseline_count = min(max(6, round(min(len(valid), 75) * 0.2)), 15)
    baseline_frames = valid[:baseline_count]
    baseline_y = statistics.median(sample[2] for sample in baseline_frames)
    baseline_spread = max(sample[2] for sample in baseline_frames) - min(
        sample[2] for sample in baseline_frames
    )
    if baseline_spread > 0.025:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Stand still with one ankle or foot visible before jumping so a stable baseline can be established.",
            "tracked_leg": tracked_side,
        }

    jump_threshold = max(0.035, baseline_spread * 3.0)
    takeoff_pos = None
    for pos in range(baseline_count, len(valid) - 1):
        if (
            valid[pos][2] <= baseline_y - jump_threshold
            and valid[pos + 1][2] <= baseline_y - jump_threshold
            and valid[pos + 1][1] - valid[pos][1] <= 300
        ):
            takeoff_pos = pos
            break
    if takeoff_pos is None:
        return {
            "detected": False,
            "attempt_status": "incomplete",
            "reason": "No takeoff was detected. Stand still, keep one leg in view, and perform one vertical jump.",
            "tracked_leg": tracked_side,
        }

    landing_pos = None
    for pos in range(takeoff_pos + 2, len(valid) - 2):
        landing_frames = valid[pos : pos + 3]
        if (
            all(abs(sample[2] - baseline_y) <= 0.025 for sample in landing_frames)
            and all(
                later[1] - earlier[1] <= 300
                for earlier, later in zip(landing_frames, landing_frames[1:])
            )
        ):
            landing_pos = pos
            break
    if landing_pos is None:
        return {
            "detected": False,
            "attempt_status": "incomplete",
            "reason": "Takeoff was detected, but a stable landing was not captured. Keep one leg in view until you land.",
            "tracked_leg": tracked_side,
        }

    landing_original_index = valid[landing_pos][0]
    prefix_observations = observations[: landing_original_index + 1]
    prefix_valid = valid[: landing_pos + 1]
    valid_ratio = len(prefix_valid) / len(prefix_observations)
    missing_foot_frames = len(prefix_observations) - len(prefix_valid)
    max_consecutive_invalid = 0
    consecutive_invalid = 0
    for sample in side_samples[tracked_side][: landing_original_index + 1]:
        if sample is None:
            consecutive_invalid += 1
            max_consecutive_invalid = max(
                max_consecutive_invalid, consecutive_invalid
            )
        else:
            consecutive_invalid = 0

    if valid_ratio < 0.70 or max_consecutive_invalid > 3:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": (
                "A single leg was not tracked reliably through landing. Keep one "
                "ankle or foot in view; brief detection loss is okay."
            ),
            "valid_frame_ratio": round(valid_ratio, 3),
            "missing_foot_frames": missing_foot_frames,
            "tracked_leg": tracked_side,
        }
    if any(
        later - earlier > 350
        for earlier, later in zip(
            timestamps[: landing_original_index + 1],
            timestamps[1 : landing_original_index + 1],
        )
    ):
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Too many frames were lost during the jump (gap over 350 ms). Repeat with a steady camera.",
            "tracked_leg": tracked_side,
        }

    takeoff_ms = valid[takeoff_pos][1]
    landing_ms = valid[landing_pos][1]
    flight_seconds = (landing_ms - takeoff_ms) / 1000.0
    if flight_seconds < 0.15 or flight_seconds > 2.0:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Detected flight time is outside the reliable 0.15–2.0 second range.",
            "flight_time_seconds": round(flight_seconds, 3),
            "tracked_leg": tracked_side,
        }

    airborne = valid[takeoff_pos : landing_pos + 1]
    if not any(sample[2] <= baseline_y - jump_threshold for sample in airborne):
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "A clear airborne phase was not detected.",
            "tracked_leg": tracked_side,
        }

    baseline_original_index = baseline_frames[-1][0]
    takeoff_original_index = valid[takeoff_pos][0]
    baseline_landmarks = observations[baseline_original_index].get("landmarks", {})
    takeoff_landmarks = observations[takeoff_original_index].get("landmarks", {})
    landing_landmarks = observations[landing_original_index].get("landmarks", {})

    def knee_angle(
        landmarks: dict[str, dict[str, float]], side: str
    ) -> Optional[float]:
        hip = _pt(landmarks, f"{side}_hip")
        knee = _pt(landmarks, f"{side}_knee")
        ankle = _pt(landmarks, f"{side}_ankle")
        if hip is None or knee is None or ankle is None:
            return None
        return calculate_angle_2d(hip, knee, ankle)

    posture_deltas: dict[str, float] = {}
    start_angle = knee_angle(baseline_landmarks, tracked_side)
    end_angle = knee_angle(landing_landmarks, tracked_side)
    takeoff_angle = knee_angle(takeoff_landmarks, tracked_side)
    if start_angle is None or end_angle is None or takeoff_angle is None:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": (
                f"Keep the tracked {tracked_side} hip, knee, and ankle visible "
                "at standing, takeoff, and landing."
            ),
            "tracked_leg": tracked_side,
        }
    posture_deltas[f"{tracked_side}_landing_knee_angle_delta_deg"] = round(
        abs(start_angle - end_angle), 1
    )
    if abs(start_angle - end_angle) > 40.0:
        return {
            "detected": False,
            "attempt_status": "invalid",
            "reason": "Takeoff and landing knee posture differed too much for the flight-time height assumption.",
            "posture_deltas": posture_deltas,
            "tracked_leg": tracked_side,
        }

    peak_y = min(sample[2] for sample in airborne)
    height_cm = round((9.81 * flight_seconds**2 / 8.0) * 100.0, 1)
    takeoff_knees = [takeoff_angle]
    landing_knees = [end_angle]
    takeoff_angles = calculate_joint_angles(takeoff_landmarks, min_visibility=0.55)
    landing_angles = calculate_joint_angles(landing_landmarks, min_visibility=0.55)
    posture_notes: list[str] = []
    if landing_knees:
        avg_land_knee = round(sum(landing_knees) / len(landing_knees), 1)
        posture_deltas["avg_landing_knee_deg"] = avg_land_knee
        if avg_land_knee > 170.0:
            posture_notes.append(
                "Land softer by absorbing impact with slight knee and hip flexion."
            )
    if "trunk_lean_deg" in landing_angles and landing_angles["trunk_lean_deg"] > 35.0:
        posture_notes.append(
            f"Keep chest taller on landing (trunk lean {landing_angles['trunk_lean_deg']}°)."
        )
    if takeoff_knees:
        posture_deltas["avg_takeoff_knee_deg"] = round(
            sum(takeoff_knees) / len(takeoff_knees), 1
        )
    posture_notes.insert(0, f"Jump tracked using the {tracked_side} leg.")

    return {
        "detected": True,
        "attempt_status": "completed",
        "validation_status": "validated_single_leg_takeoff_landing_and_posture",
        "measurement_method": "mediapipe_pose_video_flight_time",
        "flight_time_seconds": round(flight_seconds, 3),
        "jump_height_cm": height_cm,
        "tracked_leg": tracked_side,
        "valid_frame_ratio": round(valid_ratio, 3),
        "missing_foot_frames": missing_foot_frames,
        "baseline_foot_y_normalized": round(baseline_y, 4),
        "peak_foot_y_normalized": round(peak_y, 4),
        "takeoff_timestamp_ms": round(takeoff_ms, 1),
        "landing_timestamp_ms": round(landing_ms, 1),
        "takeoff_trunk_lean_deg": takeoff_angles.get("trunk_lean_deg"),
        "landing_trunk_lean_deg": landing_angles.get("trunk_lean_deg"),
        "posture_deltas": posture_deltas,
        "posture_feedback": posture_notes,
        "formula": "height_cm = (9.81 * flight_time_seconds^2 / 8) * 100",
        "note": "Flight-time estimate assumes comparable takeoff and landing body posture.",
    }


def calculate_sit_and_reach(
    zero_line_x_px: float,
    fingertip_x_px: float,
    px_per_cm: Optional[float] = None,
    heel_reference_cm: float = 38.0,
) -> dict[str, Any]:
    """Calculates sit-and-reach distance relative to the NSCA 38 cm heel line."""
    pixel_delta = round(fingertip_x_px - zero_line_x_px, 2)

    if px_per_cm is not None and px_per_cm > 0:
        reach_cm = round(heel_reference_cm + (pixel_delta / px_per_cm), 1)
        return {
            "calibrated": True,
            "reach_cm": reach_cm,
            "pixel_displacement": pixel_delta,
            "heel_reference_cm": heel_reference_cm,
            "unit": "cm",
            "message": "Calculated relative to the 38 cm heel-line reference (NSCA p. 267).",
        }

    return {
        "calibrated": False,
        "reach_cm": None,
        "pixel_displacement": pixel_delta,
        "heel_reference_cm": heel_reference_cm,
        "unit": "px",
        "message": (
            "No calibration scale supplied. Provide px_per_cm along the floor "
            "stick/box for accurate centimetre output."
        ),
    }


def analyze_sit_and_reach_sequence(
    observations: list[dict[str, Any]],
    ruler_zero_x: Optional[float] = None,
    ruler_mark_x: Optional[float] = None,
    ruler_span_cm: Optional[float] = None,
    *,
    calibration_anchors: Optional[dict[str, dict[str, float]]] = None,
    mirror_x: bool = False,
    profile_height_cm: Optional[float] = None,
) -> dict[str, Any]:
    """Scores a calibrated or profile-height-adjusted seated reach sequence."""
    has_ruler_calibration = (
        ruler_zero_x is not None
        and ruler_mark_x is not None
        and ruler_span_cm is not None
        and calibration_anchors is not None
    )
    if not has_ruler_calibration:
        if profile_height_cm is None:
            raise ValueError(
                "A valid ruler reference or saved profile height is required "
                "to estimate reach in centimetres."
            )
        return _analyze_sit_and_reach_profile_world_sequence(
            observations,
            profile_height_cm=profile_height_cm,
            mirror_x=mirror_x,
        )

    assert ruler_zero_x is not None
    assert ruler_mark_x is not None
    assert ruler_span_cm is not None
    assert calibration_anchors is not None
    calibration_span = abs(ruler_mark_x - ruler_zero_x)
    if calibration_span < 0.015:
        raise ValueError(
            "The ruler calibration marks are too close in the camera view. "
            "Tap two farther-apart markings and retry."
        )
    if not 0 < ruler_span_cm <= 100:
        raise ValueError("Enter the physical distance between the ruler marks in cm.")
    if len(observations) < 6:
        raise ValueError(
            "Record a complete seated reach: at least six clear pose frames are required."
        )

    direction = 1.0 if ruler_mark_x > ruler_zero_x else -1.0
    scale_cm_per_x = ruler_span_cm / calibration_span
    profile_parts = ("shoulder", "hip", "knee", "ankle", "foot_index")
    calibrated_sides = [
        side
        for side in ("left", "right")
        if all(
            f"{side}_{part}" in calibration_anchors
            and isinstance(calibration_anchors[f"{side}_{part}"], dict)
            and "x" in calibration_anchors[f"{side}_{part}"]
            and "y" in calibration_anchors[f"{side}_{part}"]
            for part in ("ankle", "foot_index")
        )
    ]
    if not calibrated_sides:
        raise ValueError(
            "Camera calibration landmarks are missing. Keep one ankle and toe "
            "visible, calibrate the ruler again, and retry."
        )
    tracked_side = calibrated_sides[0]

    def reliable_point(
        landmarks: dict[str, dict[str, float]],
        name: str,
    ) -> tuple[float, float] | None:
        landmark = landmarks.get(name)
        if not isinstance(landmark, dict):
            return None
        try:
            x = float(landmark["x"])
            y = float(landmark["y"])
            visibility = float(landmark.get("visibility", 0.0))
        except (KeyError, TypeError, ValueError) as exc:
            raise ValueError(
                "Pose landmarks could not be read. Reposition the camera and retry."
            ) from exc
        if visibility < 0.55 or not 0 <= x <= 1 or not 0 <= y <= 1:
            return None
        return (1.0 - x if mirror_x else x, y)

    tracked: list[tuple[float, float, float]] = []
    initial_camera_anchors: dict[str, tuple[float, float]] | None = None

    for frame_index, observation in enumerate(observations):
        landmarks = observation.get("landmarks", {})
        points = {
            part: reliable_point(landmarks, f"{tracked_side}_{part}")
            for part in profile_parts
        }
        if any(point is None for point in points.values()):
            raise ValueError(
                "Keep one clear side profile visible from shoulder through hip, "
                "knee, ankle, and toe throughout the reach."
            )
        profile = {part: point for part, point in points.items() if point is not None}
        camera_anchor_names = (
            f"{tracked_side}_ankle",
            f"{tracked_side}_foot_index",
        )
        camera_anchors = {
            camera_anchor_names[0]: profile["ankle"],
            camera_anchor_names[1]: profile["foot_index"],
        }
        if initial_camera_anchors is None:
            initial_camera_anchors = camera_anchors
            for name in camera_anchor_names:
                try:
                    calibrated_x = float(calibration_anchors[name]["x"])
                    calibrated_y = float(calibration_anchors[name]["y"])
                except (TypeError, ValueError) as exc:
                    raise ValueError(
                        "Camera calibration landmarks are invalid. Recalibrate and retry."
                    ) from exc
                if mirror_x:
                    calibrated_x = 1.0 - calibrated_x
                if math.hypot(
                    camera_anchors[name][0] - calibrated_x,
                    camera_anchors[name][1] - calibrated_y,
                ) > 0.06:
                    raise ValueError(
                        "The camera framing or seated position changed after calibration. "
                        "Keep the phone fixed and calibrate the ruler again."
                    )
        elif any(
            math.hypot(
                camera_anchors[name][0] - initial_camera_anchors[name][0],
                camera_anchors[name][1] - initial_camera_anchors[name][1],
            )
            > 0.06
            for name in camera_anchor_names
        ):
            raise ValueError(
                "The camera moved or your feet shifted during the reach. "
                "Reposition and calibrate the ruler again."
            )

        for side in ("left", "right"):
            hip = reliable_point(landmarks, f"{side}_hip")
            knee = reliable_point(landmarks, f"{side}_knee")
            ankle = reliable_point(landmarks, f"{side}_ankle")
            if hip is None or knee is None or ankle is None:
                continue
            knee_angle = calculate_angle_2d(hip, knee, ankle)
            if knee_angle < 160:
                raise ValueError(
                    "Keep both knees straight throughout the reach, then repeat."
                )

        shoulder_x, shoulder_y = profile["shoulder"]
        hip_x, hip_y = profile["hip"]
        if frame_index == 0:
            if hip_y <= shoulder_y:
                raise ValueError(
                    "Sit upright on the floor with your legs extended before reaching."
                )
            trunk_angle = math.degrees(
                math.atan2(abs(shoulder_x - hip_x), abs(hip_y - shoulder_y))
            )
            if trunk_angle > 45:
                raise ValueError(
                    "Start seated upright with your back straight before reaching."
                )

        wrists = [
            point
            for point in (
                reliable_point(landmarks, "left_wrist"),
                reliable_point(landmarks, "right_wrist"),
            )
            if point is not None
        ]
        if not wrists:
            raise ValueError(
                "Keep at least one wrist clearly visible in the side-view camera."
            )
        if len(wrists) == 2 and math.hypot(
            wrists[0][0] - wrists[1][0],
            wrists[0][1] - wrists[1][1],
        ) > 0.04:
            raise ValueError(
                "Keep both hands together and visible while you reach."
            )

        toe_x = profile["foot_index"][0]
        wrist_x = sum(wrist[0] for wrist in wrists) / len(wrists)
        reach_cm = (wrist_x - toe_x) * direction * scale_cm_per_x
        tracked.append(
            (float(observation.get("timestamp_ms", 0)), reach_cm, wrist_x)
        )

    start_reach_cm = statistics.median(
        frame[1] for frame in tracked[: max(3, len(tracked) // 5)]
    )
    peak_index = max(range(len(tracked)), key=lambda index: tracked[index][1])
    peak_reach_cm = tracked[peak_index][1]
    if peak_reach_cm - start_reach_cm < 2.0:
        raise ValueError(
            "A forward reaching movement was not detected. Reach forward slowly and retry."
        )

    held_frames = [
        frame
        for frame in tracked[peak_index:]
        if peak_reach_cm - frame[1] <= 1.5
    ]
    hold_ms = (
        held_frames[-1][0] - held_frames[0][0]
        if len(held_frames) >= 2
        else 0.0
    )
    if len(held_frames) < 3 or hold_ms < 250:
        raise ValueError(
            "Hold your maximum comfortable reach briefly before finishing the recording."
        )

    result_cm = round(peak_reach_cm, 1)
    return {
        "detected": True,
        "assessment_status": "completed",
        "reach_cm": result_cm,
        "maximum_reach_cm": result_cm,
        "starting_reach_cm": round(start_reach_cm, 1),
        "hold_duration_ms": round(hold_ms, 1),
        "tracked_frame_count": len(tracked),
        "calibrated": True,
        "measurement_confidence": "reference-calibrated",
        "measurement_accuracy_validated": False,
        "measurement_method": "mediapipe_wrist_proxy_and_ruler_scale",
        "measurement_convention": (
            "Wrist midpoint position projected along the ruler direction, "
            "measured from the toe reference plane; positive values are beyond "
            "the toes. BlazePose wrists are used as a hand proxy, not fingertips."
        ),
        "calibration": {
            "ruler_span_cm": ruler_span_cm,
            "ruler_span_normalized_x": round(calibration_span, 5),
            "cm_per_normalized_x": round(scale_cm_per_x, 3),
        },
        "scale_estimation": {
            "source": "known_length_ruler",
            "confidence_note": (
                "Reference-calibrated scale; measurement accuracy has not been "
                "validated against physical reference distances."
            ),
        },
        "unit": "cm",
    }


def _analyze_sit_and_reach_profile_world_sequence(
    observations: list[dict[str, Any]],
    *,
    profile_height_cm: float,
    mirror_x: bool,
) -> dict[str, Any]:
    if not math.isfinite(profile_height_cm) or not 100 <= profile_height_cm <= 230:
        raise ValueError(
            "A saved profile height between 100 and 230 cm is required for "
            "the profile-based estimate."
        )
    if len(observations) < 6:
        raise ValueError(
            "Record a complete seated reach: at least six clear pose frames are required."
        )

    def image_point(
        landmarks: dict[str, Any],
        name: str,
    ) -> tuple[float, float] | None:
        point = landmarks.get(name)
        if not isinstance(point, dict):
            return None
        try:
            x = float(point["x"])
            y = float(point["y"])
            visibility = float(point.get("visibility", 0.0))
        except (KeyError, TypeError, ValueError):
            return None
        if visibility < 0.55 or not 0 <= x <= 1 or not 0 <= y <= 1:
            return None
        return (1.0 - x if mirror_x else x, y)

    def world_point(
        landmarks: dict[str, Any],
        name: str,
    ) -> tuple[float, float, float] | None:
        point = landmarks.get(name)
        if not isinstance(point, dict):
            return None
        if image_point(landmarks, name) is None:
            return None
        try:
            world = (
                float(point["world_x"]),
                float(point["world_y"]),
                float(point["world_z"]),
            )
        except (KeyError, TypeError, ValueError):
            return None
        if not all(math.isfinite(value) for value in world):
            return None
        return ((-world[0] if mirror_x else world[0]), world[1], world[2])

    def midpoint(
        landmarks: dict[str, Any],
        left_name: str,
        right_name: str,
    ) -> tuple[float, float, float] | None:
        left = world_point(landmarks, left_name)
        right = world_point(landmarks, right_name)
        if left is None:
            return right
        if right is None:
            return left
        return tuple((left[index] + right[index]) / 2 for index in range(3))

    def distance(
        first: tuple[float, float, float],
        second: tuple[float, float, float],
    ) -> float:
        return math.sqrt(sum((a - b) ** 2 for a, b in zip(first, second)))

    def profile_chain_meters(
        landmarks: dict[str, Any],
    ) -> float | None:
        points = [
            world_point(landmarks, "nose"),
            midpoint(landmarks, "left_shoulder", "right_shoulder"),
            midpoint(landmarks, "left_hip", "right_hip"),
            midpoint(landmarks, "left_knee", "right_knee"),
            midpoint(landmarks, "left_ankle", "right_ankle"),
            midpoint(landmarks, "left_foot_index", "right_foot_index"),
        ]
        if any(point is None for point in points):
            return None
        length = sum(
            distance(first, second)
            for first, second in zip(points, points[1:])
            if first is not None and second is not None
        )
        return length if math.isfinite(length) and length > 0 else None

    tracked_side: str | None = None
    tracked: list[tuple[float, float]] = []
    initial_camera_anchors: dict[str, tuple[float, float]] | None = None
    scale_factors: list[float] = []
    for frame_index, observation in enumerate(observations):
        landmarks = observation.get("landmarks", {})
        if not isinstance(landmarks, dict):
            raise ValueError("Pose observations are invalid. Record the test again.")
        if tracked_side is None:
            for candidate in ("left", "right"):
                names = (
                    "shoulder",
                    "hip",
                    "knee",
                    "ankle",
                    "foot_index",
                )
                if all(
                    image_point(landmarks, f"{candidate}_{part}") is not None
                    and world_point(landmarks, f"{candidate}_{part}") is not None
                    for part in names
                ):
                    tracked_side = candidate
                    break
        if tracked_side is None:
            raise ValueError(
                "The 3D pose scale is unavailable. Keep one clear side profile "
                "visible or use the optional ruler reference."
            )

        profile_parts = ("shoulder", "hip", "knee", "ankle", "foot_index")
        image_profile = {
            part: image_point(landmarks, f"{tracked_side}_{part}")
            for part in profile_parts
        }
        world_profile = {
            part: world_point(landmarks, f"{tracked_side}_{part}")
            for part in profile_parts
        }
        if any(point is None for point in image_profile.values()):
            raise ValueError(
                "Keep one clear side profile visible from shoulder through hip, "
                "knee, ankle, and toe throughout the reach."
            )
        if any(point is None for point in world_profile.values()):
            raise ValueError(
                "MediaPipe could not estimate the 3D body scale in every frame. "
                "Reposition or use the optional ruler reference."
            )

        camera_anchor_names = (
            f"{tracked_side}_ankle",
            f"{tracked_side}_foot_index",
        )
        camera_anchors = {
            name: image_point(landmarks, name) for name in camera_anchor_names
        }
        if any(point is None for point in camera_anchors.values()):
            raise ValueError("Keep the toe and ankle visible throughout the reach.")
        if initial_camera_anchors is None:
            initial_camera_anchors = {
                name: point
                for name, point in camera_anchors.items()
                if point is not None
            }
        elif any(
            math.hypot(
                camera_anchors[name][0] - initial_camera_anchors[name][0],
                camera_anchors[name][1] - initial_camera_anchors[name][1],
            )
            > 0.06
            for name in camera_anchor_names
            if camera_anchors[name] is not None
        ):
            raise ValueError(
                "The camera moved or your feet shifted during the reach. "
                "Reposition and repeat the assessment."
            )

        for side in ("left", "right"):
            hip = image_point(landmarks, f"{side}_hip")
            knee = image_point(landmarks, f"{side}_knee")
            ankle = image_point(landmarks, f"{side}_ankle")
            if hip is not None and knee is not None and ankle is not None:
                if calculate_angle_2d(hip, knee, ankle) < 160:
                    raise ValueError(
                        "Keep both knees straight throughout the reach, then repeat."
                    )

        shoulder = image_profile["shoulder"]
        hip_image = image_profile["hip"]
        if frame_index == 0 and shoulder is not None and hip_image is not None:
            if hip_image[1] <= shoulder[1]:
                raise ValueError(
                    "Sit upright on the floor with your legs extended before reaching."
                )

        wrists = [
            point
            for point in (
                image_point(landmarks, "left_wrist"),
                image_point(landmarks, "right_wrist"),
            )
            if point is not None
        ]
        world_wrists = [
            point
            for point in (
                world_point(landmarks, "left_wrist"),
                world_point(landmarks, "right_wrist"),
            )
            if point is not None
        ]
        if not wrists or not world_wrists:
            raise ValueError(
                "Keep at least one wrist visible so the AI can track your reach."
            )
        if len(wrists) == 2 and math.hypot(
            wrists[0][0] - wrists[1][0],
            wrists[0][1] - wrists[1][1],
        ) > 0.04:
            raise ValueError("Keep both hands together while you reach.")

        chain_length_m = profile_chain_meters(landmarks)
        if chain_length_m is None:
            raise ValueError(
                "The profile-based 3D scale could not be estimated. "
                "Use the optional ruler reference."
            )
        model_chain_length_cm = chain_length_m * 100
        correction_factor = profile_height_cm / model_chain_length_cm
        if not 0.75 <= correction_factor <= 1.25:
            raise ValueError(
                "Profile height and MediaPipe 3D scale disagree too much for a "
                "centimetre estimate. Recheck profile height or use the optional ruler."
            )
        scale_factors.append(correction_factor)

        hip_world = world_point(landmarks, f"{tracked_side}_hip")
        toe_world = world_point(landmarks, f"{tracked_side}_foot_index")
        if hip_world is None or toe_world is None:
            raise ValueError("The 3D toe reference plane is not visible.")
        axis_x = toe_world[0] - hip_world[0]
        axis_z = toe_world[2] - hip_world[2]
        axis_length = math.hypot(axis_x, axis_z)
        if not math.isfinite(axis_length) or axis_length < 0.05:
            raise ValueError(
                "The camera cannot resolve the floor direction. Set it side-on "
                "at floor height and retry."
            )
        wrist_world = tuple(
            sum(point[index] for point in world_wrists) / len(world_wrists)
            for index in range(3)
        )
        reach_meters = (
            (wrist_world[0] - toe_world[0]) * axis_x
            + (wrist_world[2] - toe_world[2]) * axis_z
        ) / axis_length
        reach_cm = reach_meters * correction_factor * 100
        if not math.isfinite(reach_cm):
            raise ValueError("The 3D reach estimate is invalid. Reposition and retry.")
        tracked.append((float(observation.get("timestamp_ms", 0)), reach_cm))

    start_reach_cm = statistics.median(
        frame[1] for frame in tracked[: max(3, len(tracked) // 5)]
    )
    peak_index = max(range(len(tracked)), key=lambda index: tracked[index][1])
    peak_reach_cm = tracked[peak_index][1]
    if peak_reach_cm - start_reach_cm < 2.0:
        raise ValueError(
            "A forward reaching movement was not detected. Reach forward slowly and retry."
        )

    held_frames = [
        frame
        for frame in tracked[peak_index:]
        if peak_reach_cm - frame[1] <= 1.5
    ]
    hold_ms = (
        held_frames[-1][0] - held_frames[0][0]
        if len(held_frames) >= 2
        else 0.0
    )
    if len(held_frames) < 3 or hold_ms < 250:
        raise ValueError(
            "Hold your maximum comfortable reach briefly before finishing the recording."
        )

    median_correction = statistics.median(scale_factors)
    return {
        "detected": True,
        "assessment_status": "completed",
        "reach_cm": round(peak_reach_cm, 1),
        "maximum_reach_cm": round(peak_reach_cm, 1),
        "starting_reach_cm": round(start_reach_cm, 1),
        "hold_duration_ms": round(hold_ms, 1),
        "tracked_frame_count": len(tracked),
        "calibrated": False,
        "measurement_confidence": "low",
        "measurement_accuracy_validated": False,
        "measurement_method": "mediapipe_world_landmarks_profile_height_adjusted",
        "measurement_convention": (
            "Three-dimensional wrist midpoint projected onto the horizontal "
            "hip-to-toe axis, measured from the toe reference plane. MediaPipe "
            "world coordinates are profile-height adjusted; wrists proxy the hands."
        ),
        "scale_estimation": {
            "source": "saved_profile_height_cm",
            "profile_height_cm": round(profile_height_cm, 1),
            "model_chain_length_cm": round(
                statistics.median(
                    profile_height_cm / factor for factor in scale_factors
                ),
                1,
            ),
            "correction_factor": round(median_correction, 3),
            "confidence_note": (
                "Low-confidence estimate; not physically validated against a "
                "known reference. Use optional ruler calibration for a stronger scale."
            ),
        },
        "unit": "cm",
    }


def calculate_ruler_drop_reaction_time(
    *,
    drop_distance_cm: Optional[float] = None,
    release_frame: Optional[int] = None,
    catch_frame: Optional[int] = None,
    fps: Optional[float] = None,
) -> dict[str, Any]:
    """Calculates simple reaction time in ms via free-fall physics or frame timestamps."""
    if release_frame is not None and catch_frame is not None and fps is not None:
        if fps <= 0:
            raise ValueError("Camera FPS must be positive.")
        if catch_frame <= release_frame:
            raise ValueError("Catch frame must occur after release frame.")
        dt_seconds = (catch_frame - release_frame) / fps
        return {
            "method": "opencv_frame_timing",
            "reaction_time_ms": round(dt_seconds * 1000.0, 1),
            "frames_elapsed": catch_frame - release_frame,
            "fps": fps,
            "unit": "ms",
            "calibrated": True,
            "note": f"Frame quantization uncertainty is approximately ±{round(500.0 / fps, 1)} ms.",
        }

    if drop_distance_cm is not None:
        if drop_distance_cm <= 0 or drop_distance_cm > 100:
            raise ValueError("Drop distance must be between 0 and 100 cm.")
        distance_m = drop_distance_cm / 100.0
        time_s = math.sqrt((2.0 * distance_m) / GRAVITY_M_S2)
        return {
            "method": "free_fall_physics",
            "drop_distance_cm": round(drop_distance_cm, 1),
            "reaction_time_ms": round(time_s * 1000.0, 1),
            "unit": "ms",
            "calibrated": True,
            "note": "Computed using t = sqrt(2d / g) with g = 9.80665 m/s².",
        }

    raise ValueError(
        "Provide either drop_distance_cm or (release_frame, catch_frame, fps)."
    )


def calculate_y_balance_score(
    *,
    anterior_cm: float,
    posteromedial_cm: float,
    posterolateral_cm: float,
    limb_length_cm: float,
) -> dict[str, Any]:
    """Calculates Y-Balance composite reach score normalized to stance limb length."""
    if limb_length_cm <= 0:
        raise ValueError("Limb length must be greater than 0 cm.")
    if anterior_cm < 0 or posteromedial_cm < 0 or posterolateral_cm < 0:
        raise ValueError("Reach distances cannot be negative.")

    total_reach = anterior_cm + posteromedial_cm + posterolateral_cm
    composite_pct = round((total_reach / (3.0 * limb_length_cm)) * 100.0, 1)
    return {
        "anterior_cm": round(anterior_cm, 1),
        "posteromedial_cm": round(posteromedial_cm, 1),
        "posterolateral_cm": round(posterolateral_cm, 1),
        "limb_length_cm": round(limb_length_cm, 1),
        "composite_score_pct": composite_pct,
        "unit": "% LL",
        "calibrated": True,
        "note": "Composite Score = ((ANT + PM + PL) / (3 × Limb Length)) × 100.",
    }


def _pt(
    landmarks: dict[str, dict[str, float]],
    name: str,
    min_visibility: float = 0.5,
) -> Optional[tuple[float, float]]:
    lm = landmarks.get(name)
    if not lm:
        return None
    if float(lm.get("visibility", 0.0)) < min_visibility:
        return None
    x = float(lm.get("x", -1.0))
    y = float(lm.get("y", -1.0))
    if not (0.0 <= x <= 1.0 and 0.0 <= y <= 1.0):
        return None
    return (x, y)


def _pick_visible_side(
    landmarks: dict[str, dict[str, float]],
    left_name: str,
    right_name: str,
    min_visibility: float = 0.5,
) -> tuple[str, Optional[tuple[float, float]]]:
    left = landmarks.get(left_name)
    right = landmarks.get(right_name)
    l_vis = float(left.get("visibility", 0.0)) if left else 0.0
    r_vis = float(right.get("visibility", 0.0)) if right else 0.0
    if r_vis >= l_vis and r_vis >= min_visibility and right:
        pt = _pt(landmarks, right_name, min_visibility)
        if pt is not None:
            return "right", pt
    if l_vis >= min_visibility and left:
        pt = _pt(landmarks, left_name, min_visibility)
        if pt is not None:
            return "left", pt
    return "none", None


def _angle_from_vertical(
    bottom: tuple[float, float],
    top: tuple[float, float],
) -> float:
    """Returns degrees away from pure vertical (0° = upright, 90° = horizontal)."""
    dx = top[0] - bottom[0]
    dy = bottom[1] - top[1]  # Y decreases upward
    mag = math.hypot(dx, dy)
    if mag == 0.0:
        return 0.0
    cos_theta = max(-1.0, min(1.0, dy / mag))
    return round(math.degrees(math.acos(cos_theta)), 1)


def _horizontal_tilt_deg(
    left: tuple[float, float],
    right: tuple[float, float],
) -> float:
    """Returns unsigned degrees tilt from horizontal between left/right pair."""
    dx = abs(right[0] - left[0])
    dy = abs(right[1] - left[1])
    if dx == 0.0 and dy == 0.0:
        return 0.0
    return round(math.degrees(math.atan2(dy, dx)), 1)


def calculate_joint_angles(
    landmarks: dict[str, dict[str, float]],
    min_visibility: float = 0.5,
) -> dict[str, float]:
    """Calculates bilateral joint angles, trunk lean, and pelvic/shoulder tilt.

    Omits any angle whose constituent landmarks fall below min_visibility so
    downstream posture logic never reasons on unreliable detections.
    """
    angles: dict[str, float] = {}
    for side in ("left", "right"):
        shoulder = _pt(landmarks, f"{side}_shoulder", min_visibility)
        elbow = _pt(landmarks, f"{side}_elbow", min_visibility)
        wrist = _pt(landmarks, f"{side}_wrist", min_visibility)
        hip = _pt(landmarks, f"{side}_hip", min_visibility)
        knee = _pt(landmarks, f"{side}_knee", min_visibility)
        ankle = _pt(landmarks, f"{side}_ankle", min_visibility)
        foot = _pt(landmarks, f"{side}_foot_index", min_visibility)

        if shoulder and elbow and wrist:
            angles[f"{side}_elbow_deg"] = calculate_angle_2d(shoulder, elbow, wrist)
        if hip and shoulder and elbow:
            angles[f"{side}_shoulder_deg"] = calculate_angle_2d(hip, shoulder, elbow)
        if shoulder and hip and knee:
            angles[f"{side}_hip_deg"] = calculate_angle_2d(shoulder, hip, knee)
        if hip and knee and ankle:
            angles[f"{side}_knee_deg"] = calculate_angle_2d(hip, knee, ankle)
        if knee and ankle and foot:
            angles[f"{side}_ankle_deg"] = calculate_angle_2d(knee, ankle, foot)

    # Convenience primary-side keys for backward compatibility & concise UI display.
    side, _ = _pick_visible_side(landmarks, "left_shoulder", "right_shoulder", min_visibility)
    if side != "none":
        for joint in ("elbow_deg", "shoulder_deg", "hip_deg", "knee_deg", "ankle_deg"):
            key = f"{side}_{joint}"
            if key in angles:
                angles[joint] = angles[key]
    for joint in ("elbow_deg", "shoulder_deg", "hip_deg", "knee_deg", "ankle_deg"):
        if joint not in angles:
            fallback_key = f"right_{joint}" if f"right_{joint}" in angles else f"left_{joint}"
            if fallback_key in angles:
                angles[joint] = angles[fallback_key]

    l_shoulder = _pt(landmarks, "left_shoulder", min_visibility)
    r_shoulder = _pt(landmarks, "right_shoulder", min_visibility)
    l_hip = _pt(landmarks, "left_hip", min_visibility)
    r_hip = _pt(landmarks, "right_hip", min_visibility)
    if l_shoulder and r_shoulder and l_hip and r_hip:
        mid_shoulder = ((l_shoulder[0] + r_shoulder[0]) / 2.0, (l_shoulder[1] + r_shoulder[1]) / 2.0)
        mid_hip = ((l_hip[0] + r_hip[0]) / 2.0, (l_hip[1] + r_hip[1]) / 2.0)
        angles["trunk_lean_deg"] = _angle_from_vertical(mid_hip, mid_shoulder)
    elif side != "none":
        s_pt = _pt(landmarks, f"{side}_shoulder", min_visibility)
        h_pt = _pt(landmarks, f"{side}_hip", min_visibility)
        if s_pt and h_pt:
            angles["trunk_lean_deg"] = _angle_from_vertical(h_pt, s_pt)

    if l_hip and r_hip:
        angles["hip_tilt_deg"] = _horizontal_tilt_deg(l_hip, r_hip)
    if l_shoulder and r_shoulder:
        angles["shoulder_tilt_deg"] = _horizontal_tilt_deg(l_shoulder, r_shoulder)

    return angles


def _check_knee_valgus(
    landmarks: dict[str, dict[str, float]],
    min_visibility: float = 0.65,
) -> Optional[str]:
    """Detects inward knee collapse in frontal view when all 6 lower-limb points are reliable."""
    l_hip = _pt(landmarks, "left_hip", min_visibility)
    r_hip = _pt(landmarks, "right_hip", min_visibility)
    l_knee = _pt(landmarks, "left_knee", min_visibility)
    r_knee = _pt(landmarks, "right_knee", min_visibility)
    l_ankle = _pt(landmarks, "left_ankle", min_visibility)
    r_ankle = _pt(landmarks, "right_ankle", min_visibility)
    if not all((l_hip, r_hip, l_knee, r_knee, l_ankle, r_ankle)):
        return None
    hip_width = abs(l_hip[0] - r_hip[0])  # type: ignore[index]
    ankle_width = abs(l_ankle[0] - r_ankle[0])  # type: ignore[index]
    knee_width = abs(l_knee[0] - r_knee[0])  # type: ignore[index]
    # Only flag valgus when athlete faces camera (meaningful horizontal separation).
    if hip_width < 0.06 or ankle_width < 0.04:
        return None
    if knee_width < min(hip_width, ankle_width) * 0.72:
        return "Keep your knees aligned over your toes—avoid letting knees cave inward."
    return None


def _movement_status_for_test(
    test_id: str,
    landmarks: dict[str, dict[str, float]],
    angles: dict[str, float],
    passed: bool,
    exercise_id: Optional[str] = None,
) -> str:
    if not landmarks:
        return "no_athlete"
    knee = angles.get("knee_deg")
    hip = angles.get("hip_deg")
    elbow = angles.get("elbow_deg")
    trunk = angles.get("trunk_lean_deg")
    if test_id == "vertical_jump":
        if not passed:
            return "reposition"
        if knee is not None and knee < 130:
            return "countermovement_load"
        return "standing_ready"
    if test_id == "one_rm":
        if not passed:
            return "reposition"
        if exercise_id == "squat" and knee is not None:
            if knee < 105:
                return "squat_bottom"
            if knee < 150:
                return "squat_transition"
            return "standing_lockout"
        if exercise_id == "deadlift" and hip is not None:
            if hip < 120:
                return "hip_hinge_bottom"
            if hip < 155:
                return "pull_transition"
            return "standing_lockout"
        if exercise_id in ("bench_press", "biceps_curl", "triceps_pushdown") and elbow is not None:
            if elbow < 85:
                return "elbow_flexed"
            if elbow > 150:
                return "elbow_extended"
            return "mid_rep"
        return "ready"
    if test_id == "y_balance":
        l_ankle = _pt(landmarks, "left_ankle", 0.55)
        r_ankle = _pt(landmarks, "right_ankle", 0.55)
        if l_ankle and r_ankle and abs(l_ankle[1] - r_ankle[1]) >= 0.03:
            return "single_leg_reach"
        return "stance_ready" if passed else "reposition"
    if test_id == "ruler_drop":
        return "hand_ready" if passed else "reposition"
    return "ready" if passed else "reposition"


def evaluate_posture_for_test(
    test_id: str,
    landmarks: dict[str, dict[str, float]],
    exercise_id: Optional[str] = None,
) -> dict[str, Any]:
    """Rule-based visibility, joint-angle & real-time posture verification on BlazePose landmarks.

    Never issues posture criticism based on missing or low-confidence landmarks.
    """
    if not landmarks:
        return {
            "athlete_detected": False,
            "positioning_passed": False,
            "visibility_checks": {},
            "angles": {},
            "joint_positions": {},
            "posture_corrections": [],
            "movement_status": "no_athlete",
            "guidance": [
                "No athlete detected in frame. Ensure good lighting and step back so your body fits fully inside the frame."
            ],
        }

    side, shoulder = _pick_visible_side(landmarks, "left_shoulder", "right_shoulder")
    elbow = _pt(landmarks, f"{side}_elbow") if side != "none" else None
    wrist = _pt(landmarks, f"{side}_wrist") if side != "none" else None
    hip = _pt(landmarks, f"{side}_hip") if side != "none" else None
    knee = _pt(landmarks, f"{side}_knee") if side != "none" else None
    ankle = _pt(landmarks, f"{side}_ankle") if side != "none" else None

    visibility = {
        "shoulder": shoulder is not None,
        "elbow": elbow is not None,
        "wrist": wrist is not None,
        "hip": hip is not None,
        "knee": knee is not None,
        "ankle": ankle is not None,
    }
    angles = calculate_joint_angles(landmarks, min_visibility=0.5)
    reliable_angles = calculate_joint_angles(landmarks, min_visibility=0.6)

    joint_positions: dict[str, dict[str, float]] = {}
    for name in (
        "left_shoulder", "right_shoulder",
        "left_elbow", "right_elbow",
        "left_wrist", "right_wrist",
        "left_hip", "right_hip",
        "left_knee", "right_knee",
        "left_ankle", "right_ankle",
    ):
        pt = _pt(landmarks, name, 0.5)
        if pt is not None:
            joint_positions[name] = {
                "x": round(pt[0], 4),
                "y": round(pt[1], 4),
                "visibility": round(float(landmarks[name].get("visibility", 0.0)), 3),
            }

    guidance: list[str] = []
    corrections: list[dict[str, str]] = []
    passed = True
    sit_profile_visible = False
    sit_profile_side: Optional[str] = None
    sit_unreliable_landmarks: list[str] = []

    def add_correction(part: str, severity: str, message: str) -> None:
        corrections.append({"part": part, "severity": severity, "message": message})
        if message not in guidance:
            guidance.append(message)

    valgus_msg = _check_knee_valgus(landmarks, min_visibility=0.65)

    if test_id == "vertical_jump":
        for part in ("shoulder", "hip", "knee", "ankle", "wrist"):
            if not visibility[part]:
                passed = False
                guidance.append(f"Keep your {part} visible in the camera frame.")
        for foot_name in (
            "left_ankle",
            "right_ankle",
            "left_foot_index",
            "right_foot_index",
        ):
            if _pt(landmarks, foot_name) is None:
                passed = False
                guidance.append(
                    "Keep both ankles and feet fully visible in the camera frame."
                )
                break
        if passed and "knee_deg" in angles and angles["knee_deg"] < 150:
            add_correction(
                "knee",
                "warning",
                "Stand tall with legs straight before recording standing reach.",
            )
            passed = False
        if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 22:
            add_correction(
                "back",
                "warning",
                f"Keep your back upright and chest tall (trunk lean {reliable_angles['trunk_lean_deg']}°).",
            )
        if valgus_msg:
            add_correction("knee", "warning", valgus_msg)
        if "hip_tilt_deg" in reliable_angles and reliable_angles["hip_tilt_deg"] > 10:
            add_correction(
                "hip",
                "warning",
                "Level your hips evenly before takeoff and on landing.",
            )

    elif test_id == "one_rm":
        if exercise_id in ("bench_press", "biceps_curl", "triceps_pushdown"):
            for part in ("shoulder", "elbow", "wrist"):
                if not visibility[part]:
                    passed = False
                    guidance.append(f"Position camera so your {part} is clearly visible.")
            if passed and exercise_id == "biceps_curl":
                if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 18:
                    add_correction(
                        "back",
                        "warning",
                        "Keep your torso still—avoid leaning back or swinging the weight.",
                    )
            if passed and exercise_id == "triceps_pushdown":
                if "shoulder_deg" in reliable_angles and reliable_angles["shoulder_deg"] > 35:
                    add_correction(
                        "shoulder",
                        "warning",
                        "Tuck your elbows close to your ribs while extending.",
                    )
        else:
            for part in ("shoulder", "hip", "knee", "ankle"):
                if not visibility[part]:
                    passed = False
                    guidance.append(f"Position camera side-on so your {part} is visible.")
            if passed and exercise_id == "squat":
                if valgus_msg:
                    add_correction("knee", "warning", valgus_msg)
                if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 45:
                    add_correction(
                        "back",
                        "warning",
                        "Lift your chest and brace your core to reduce excessive forward lean.",
                    )
                if "hip_tilt_deg" in reliable_angles and reliable_angles["hip_tilt_deg"] > 12:
                    add_correction("hip", "warning", "Keep your hips level throughout the squat.")
            elif passed and exercise_id == "deadlift":
                if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 68:
                    add_correction(
                        "back",
                        "warning",
                        "Set your hips lower and keep your back flat before pulling.",
                    )
                if "hip_deg" in reliable_angles and reliable_angles["hip_deg"] < 45:
                    add_correction(
                        "hip",
                        "warning",
                        "Maintain a neutral hip hinge instead of rounding forward.",
                    )
            elif passed and exercise_id == "calf_raise":
                if "knee_deg" in reliable_angles and reliable_angles["knee_deg"] < 155:
                    add_correction(
                        "knee",
                        "warning",
                        "Keep your knees extended straight during calf raises.",
                    )

    elif test_id == "sit_and_reach":
        profile_parts = ("shoulder", "hip", "knee", "ankle", "foot_index")
        for candidate_side in ("left", "right"):
            if all(
                _pt(landmarks, f"{candidate_side}_{part}", 0.55) is not None
                for part in profile_parts
            ):
                sit_profile_side = candidate_side
                break
        wrist_visible = any(
            _pt(landmarks, f"{candidate_side}_wrist", 0.55) is not None
            for candidate_side in ("left", "right")
        )
        sit_profile_visible = sit_profile_side is not None and wrist_visible
        if sit_profile_side is None:
            sit_unreliable_landmarks = [
                f"{candidate_side}_{part}"
                for candidate_side in ("left", "right")
                for part in profile_parts
                if _pt(landmarks, f"{candidate_side}_{part}", 0.55) is None
            ]
        else:
            sit_unreliable_landmarks = [
                f"{sit_profile_side}_{part}"
                for part in profile_parts
                if _pt(landmarks, f"{sit_profile_side}_{part}", 0.55) is None
            ]
        if not wrist_visible:
            sit_unreliable_landmarks.extend(("left_wrist", "right_wrist"))

        visibility = {
            f"{sit_profile_side}_{part}": True
            for part in profile_parts
        } if sit_profile_side is not None else {
            f"{candidate_side}_{part}": _pt(
                landmarks, f"{candidate_side}_{part}", 0.55
            ) is not None
            for candidate_side in ("left", "right")
            for part in profile_parts
        }
        visibility["wrist"] = wrist_visible
        if not sit_profile_visible:
            passed = False
            guidance.append(
                "Use a floor-height side view with one clear shoulder-to-toe "
                "profile and at least one visible wrist."
            )
        for candidate_side in ("left", "right"):
            hip = _pt(landmarks, f"{candidate_side}_hip", 0.55)
            knee = _pt(landmarks, f"{candidate_side}_knee", 0.55)
            ankle = _pt(landmarks, f"{candidate_side}_ankle", 0.55)
            if hip is None or knee is None or ankle is None:
                continue
            knee_angle = calculate_angle_2d(hip, knee, ankle)
            if knee_angle < 160:
                passed = False
                add_correction(
                    "knee",
                    "error",
                    "Keep both knees fully extended.",
                )
                break
        if passed and sit_profile_side is not None:
            shoulder = _pt(
                landmarks, f"{sit_profile_side}_shoulder", 0.55
            )
            hip = _pt(landmarks, f"{sit_profile_side}_hip", 0.55)
            if shoulder is not None and hip is not None and hip[1] <= shoulder[1]:
                passed = False
                guidance.append(
                    "Sit upright on the floor before starting the reach."
                )

    elif test_id == "y_balance":
        for part in ("hip", "knee", "ankle"):
            if not visibility[part]:
                passed = False
                guidance.append(f"Step back so your stance {part} and floor grid are visible.")
        l_ankle = _pt(landmarks, "left_ankle")
        r_ankle = _pt(landmarks, "right_ankle")
        if passed and l_ankle and r_ankle:
            vertical_sep = abs(l_ankle[1] - r_ankle[1])
            if vertical_sep < 0.02:
                guidance.append("Begin in a controlled single-leg stance when ready.")
        if valgus_msg:
            add_correction("knee", "warning", valgus_msg)
        if "hip_tilt_deg" in reliable_angles and reliable_angles["hip_tilt_deg"] > 12:
            add_correction(
                "hip",
                "warning",
                f"Keep your pelvis level (current hip tilt: {reliable_angles['hip_tilt_deg']}°).",
            )
        if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 25:
            add_correction(
                "back",
                "warning",
                "Control your torso—avoid leaning sideways to gain reach.",
            )

    elif test_id == "ruler_drop":
        if not visibility["wrist"] and not visibility["elbow"]:
            passed = False
            guidance.append("Keep your catching hand and the full ruler clearly in view.")
        if "trunk_lean_deg" in reliable_angles and reliable_angles["trunk_lean_deg"] > 25:
            add_correction(
                "back",
                "warning",
                "Sit or stand upright so your reaction arm stays steady.",
            )

    elif test_id == "wall_toss":
        l_wrist = _pt(landmarks, "left_wrist")
        r_wrist = _pt(landmarks, "right_wrist")
        if l_wrist is None and r_wrist is None:
            passed = False
            guidance.append("Ensure both hands and the ball are visible in the frame.")
        elif l_wrist is None or r_wrist is None:
            passed = False
            guidance.append("Step back slightly so BOTH hands stay inside the camera view.")

    if passed and not guidance:
        add_correction("posture", "ok", "Starting position verified. You are ready to begin.")

    movement_status = _movement_status_for_test(
        test_id,
        landmarks,
        angles,
        passed,
        exercise_id=exercise_id,
    )

    return {
        "athlete_detected": True,
        "positioning_passed": passed,
        "visibility_checks": visibility,
        **(
            {
                "required_landmarks_visible": sit_profile_visible,
                "unreliable_landmarks": sit_unreliable_landmarks,
            }
            if test_id == "sit_and_reach"
            else {}
        ),
        "angles": angles,
        "joint_positions": joint_positions,
        "posture_corrections": corrections,
        "movement_status": movement_status,
        "guidance": guidance,
    }


def analyze_y_balance_sequence(
    observations: list[dict[str, Any]],
) -> dict[str, Any]:
    """Analyzes stance stability, pelvic tilt, trunk lean, and reach excursion from video."""
    if len(observations) < 10:
        return {
            "detected": False,
            "reason": "Record at least 10 clear frames showing your single-leg balance reaches.",
        }

    hip_tilts: list[float] = []
    trunk_leans: list[float] = []
    knee_angles: list[float] = []
    valgus_frames = 0
    single_leg_frames = 0
    reliable_frames = 0
    foot_separations: list[float] = []

    for obs in observations:
        landmarks = obs.get("landmarks", {})
        if not landmarks:
            continue
        angles = calculate_joint_angles(landmarks, min_visibility=0.55)
        if not angles:
            continue
        reliable_frames += 1
        if "hip_tilt_deg" in angles:
            hip_tilts.append(angles["hip_tilt_deg"])
        if "trunk_lean_deg" in angles:
            trunk_leans.append(angles["trunk_lean_deg"])
        if "knee_deg" in angles:
            knee_angles.append(angles["knee_deg"])
        if _check_knee_valgus(landmarks, min_visibility=0.6):
            valgus_frames += 1
        l_ankle = _pt(landmarks, "left_ankle", 0.55)
        r_ankle = _pt(landmarks, "right_ankle", 0.55)
        if l_ankle and r_ankle:
            sep = math.hypot(r_ankle[0] - l_ankle[0], r_ankle[1] - l_ankle[1])
            foot_separations.append(sep)
            if abs(l_ankle[1] - r_ankle[1]) >= 0.025:
                single_leg_frames += 1

    if reliable_frames < 8:
        return {
            "detected": False,
            "reason": "Insufficient reliable body landmarks. Keep full stance leg and hips visible.",
        }

    max_hip_tilt = round(max(hip_tilts), 1) if hip_tilts else None
    max_trunk_lean = round(max(trunk_leans), 1) if trunk_leans else None
    min_knee_angle = round(min(knee_angles), 1) if knee_angles else None
    max_sep_norm = round(max(foot_separations), 3) if foot_separations else None
    posture_notes: list[str] = []
    if valgus_frames >= 3:
        posture_notes.append("Keep stance knee tracking over toes; inward knee collapse detected.")
    if max_hip_tilt is not None and max_hip_tilt > 12.0:
        posture_notes.append(f"Pelvic tilt reached {max_hip_tilt}°; keep hips more level.")
    if max_trunk_lean is not None and max_trunk_lean > 25.0:
        posture_notes.append(f"Trunk lean reached {max_trunk_lean}°; maintain upright control.")
    if not posture_notes:
        posture_notes.append("Good stance control maintained across the recorded reach.")

    return {
        "detected": True,
        "reliable_frames": reliable_frames,
        "single_leg_frames": single_leg_frames,
        "max_hip_tilt_deg": max_hip_tilt,
        "max_trunk_lean_deg": max_trunk_lean,
        "min_stance_knee_deg": min_knee_angle,
        "valgus_frame_count": valgus_frames,
        "max_foot_separation_normalized": max_sep_norm,
        "posture_feedback": posture_notes,
        "note": "Exact reach distances (cm) require measured floor tape and limb length.",
    }


def build_feedback(
    test_id: str,
    result_value: Optional[float],
    unit: str,
    *,
    exercise_id: Optional[str] = None,
    calibrated: bool = True,
) -> list[str]:
    """Generates transparent, rule-based feedback without inventing clinical norms."""
    feedback: list[str] = []
    if not calibrated:
        feedback.append(
            "Measurement is uncalibrated; add a physical reference scale before comparing across sessions."
        )
        return feedback

    if result_value is None:
        return ["Complete the assessment inputs to generate your summary."]

    if test_id == "vertical_jump":
        feedback.append(f"Recorded vertical jump height: {result_value:.1f} {unit}.")
        feedback.append(
            "Focus on rapid countermovement extension and soft, symmetrical knee-flexed landings."
        )
        feedback.append(
            "Retest under identical footwear, floor surface, and warm-up conditions (NSCA 3rd Ed., p. 253)."
        )
    elif test_id == "one_rm":
        label = (exercise_id or "strength").replace("_", " ").title()
        feedback.append(f"Estimated 1RM for {label}: {result_value:.1f} {unit} (Epley formula from entered weight and reps).")
        feedback.append(
            "Use this estimate to guide progressive training loads safely under supervision."
        )
    elif test_id == "sit_and_reach":
        feedback.append(f"Recorded reach score: {result_value:.1f} {unit}.")
        if result_value < 38.0:
            feedback.append(
                "Score is below the 38 cm (15 in) heel-line reference; consistent nonballistic hamstring mobility work is recommended."
            )
        else:
            feedback.append(
                "Reached at or beyond the 38 cm heel-line reference. Maintain the same test device on retests."
            )
    elif test_id == "ruler_drop":
        feedback.append(f"Estimated visual reaction time: {result_value:.1f} {unit}.")
        feedback.append(
            "Average 3–5 randomized drops for reliable tracking; phone frame rate limits frame-timing precision."
        )
    elif test_id == "y_balance":
        feedback.append(f"Y-Balance composite score: {result_value:.1f}{unit}.")
        feedback.append(
            "Compare left vs. right stance scores during training to monitor dynamic balance symmetry and pelvic control."
        )
    elif test_id == "wall_toss":
        feedback.append(f"Recorded alternating catches: {int(round(result_value))} {unit}.")
        feedback.append(
            "Use the same wall distance (2 m), ball type, and 30 s duration on future sessions."
        )
    return feedback
