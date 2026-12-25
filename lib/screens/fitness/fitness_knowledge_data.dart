import 'package:material_ui/material_ui.dart';

/// Specification for one of the six 1RM Strength exercises.
class StrengthExerciseSpec {
  const StrengthExerciseSpec({
    required this.id,
    required this.muscleGroup,
    required this.name,
    required this.summary,
    required this.equipment,
    required this.cameraPlacement,
    required this.startingPosition,
    required this.endingPosition,
    required this.steps,
    required this.safetyPrecautions,
    required this.references,
    this.cameraDistance = 'About 2–3 m away',
    this.cameraAngle = 'Side view at working height',
  });

  final String id;
  final String muscleGroup;
  final String name;
  final String summary;
  final List<String> equipment;
  final String cameraPlacement;
  final String startingPosition;
  final String endingPosition;
  final List<String> steps;
  final List<String> safetyPrecautions;
  final List<String> references;
  final String cameraDistance;
  final String cameraAngle;
}

/// Specification for one of the six AthletiQ Fitness Assessments.
class FitnessTestSpec {
  const FitnessTestSpec({
    required this.id,
    required this.category,
    required this.name,
    required this.shortName,
    required this.unit,
    required this.icon,
    required this.requiresCalibration,
    required this.summary,
    required this.equipment,
    required this.cameraPlacement,
    required this.startingPosition,
    required this.endingPosition,
    required this.steps,
    required this.safetyPrecautions,
    required this.biomechanics,
    required this.scoringMethod,
    required this.calibrationNote,
    required this.references,
    this.whyItMatters = '',
    this.preparation = const [],
    this.equipmentSetup = const [],
    this.cameraDistance = '',
    this.cameraAngle = '',
    this.liveStartPrompt = '',
    this.resultExplanation = '',
  });

  final String id;
  final String category;
  final String name;
  final String shortName;
  final String unit;
  final IconData icon;
  final bool requiresCalibration;
  final String summary;
  final List<String> equipment;
  final String cameraPlacement;
  final String startingPosition;
  final String endingPosition;
  final List<String> steps;
  final List<String> safetyPrecautions;
  final String biomechanics;
  final String scoringMethod;
  final String calibrationNote;
  final List<String> references;
  final String whyItMatters;
  final List<String> preparation;
  final List<String> equipmentSetup;
  final String cameraDistance;
  final String cameraAngle;
  final String liveStartPrompt;
  final String resultExplanation;
}

/// Athlete-friendly guides for all five AthletiQ Fitness Assessments.
/// Technical/scientific references are stored separately in `biomechanics` and `references`.
class FitnessKnowledgeData {
  FitnessKnowledgeData._();

  static const List<StrengthExerciseSpec> strengthExercises = [
    StrengthExerciseSpec(
      id: 'bench_press',
      muscleGroup: 'Chest',
      name: 'Bench Press',
      summary: 'Checks your chest and upper-body pushing strength.',
      equipment: [
        'Flat bench and sturdy rack',
        'Barbell with weight plates and clips',
        'A helper (spotter) standing behind the bench',
      ],
      cameraDistance: 'About 2 m away',
      cameraAngle: 'Side view at bench height',
      cameraPlacement: 'Place the phone to the side at bench height so your shoulder, elbow, and wrist stay visible.',
      startingPosition: 'Lie flat on your back with feet firmly on the floor. Hold the bar straight above your chest.',
      endingPosition: 'Lower the bar slowly to your chest, then press smoothly back up until arms are straight.',
      steps: [
        'Do 5 to 10 easy warm-up reps and rest for 1 minute.',
        'Do 2 to 5 medium warm-up reps and rest for 2 minutes.',
        'Have your helper ready behind the bench.',
        'Lift a safe, challenging weight for 3 to 10 clean reps.',
        'Enter the weight lifted and clean reps to estimate your 1RM.',
      ],
      safetyPrecautions: [
        'Always have a trained helper spot you.',
        'Wrap your thumbs fully around the bar.',
        'Do not bounce the bar off your chest.',
        'Stop right away if you feel shoulder, elbow, or chest pain.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), pp. 254, 342–343, 396',
      ],
    ),
    StrengthExerciseSpec(
      id: 'biceps_curl',
      muscleGroup: 'Biceps',
      name: 'Biceps Curl',
      summary: 'Checks your front-arm pulling and lifting strength.',
      equipment: ['Dumbbells or a barbell with clips', 'Flat, non-slip floor'],
      cameraDistance: 'About 2 m away',
      cameraAngle: 'Side-front view at chest height',
      cameraPlacement: 'Place the phone slightly to the side so your shoulder, elbow, wrist, and upper body are clear.',
      startingPosition: 'Stand tall with feet hip-width apart and elbows tucked close to your sides.',
      endingPosition: 'Curl the weight smoothly toward your shoulders without swinging your back.',
      steps: [
        'Warm up with 5 to 10 light curls.',
        'Keep your elbows close to your ribs the whole time.',
        'Lift the weight smoothly up to shoulder level.',
        'Lower slowly until your arms are straight again.',
        'Enter the weight and clean reps you finished.',
      ],
      safetyPrecautions: [
        'Pick a weight you can lift for 6 to 10 clean reps.',
        'Do not lean back or use momentum to swing the weight.',
        'Stop if your wrist, elbow, or shoulder hurts.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), p. 396',
        'Introduction to Sports Biomechanics (2nd Ed.), Figure 1.3',
      ],
    ),
    StrengthExerciseSpec(
      id: 'triceps_pushdown',
      muscleGroup: 'Triceps',
      name: 'Triceps Pushdown',
      summary: 'Checks the strength in the back of your upper arms.',
      equipment: [
        'Cable machine with bar or rope attachment',
        'Flat, non-slip floor',
      ],
      cameraDistance: 'About 2 m away',
      cameraAngle: 'Side view at chest height',
      cameraPlacement: 'Place the phone to the side so your shoulder, elbow, wrist, and hips are visible.',
      startingPosition: 'Stand tall facing the machine. Bend slightly forward and keep elbows tucked against your sides.',
      endingPosition:
          'Push the handle straight down until your arms are fully extended.',
      steps: [
        'Warm up with 5 to 10 light pushdowns.',
        'Keep your upper arms still beside your ribs.',
        'Push smoothly down until your arms straighten.',
        'Return slowly back to the starting bend.',
        'Enter the weight and clean reps you completed.',
      ],
      safetyPrecautions: [
        'Use a weight you can control for 6 to 10 clean reps.',
        'Do not let your elbows drift forward or flare out.',
        'Stop if you feel sharp elbow or wrist pain.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), p. 396',
      ],
    ),
    StrengthExerciseSpec(
      id: 'squat',
      muscleGroup: 'Legs',
      name: 'Back Squat',
      summary: 'Checks your lower-body leg and hip strength.',
      equipment: [
        'Squat rack with safety bars',
        'Barbell with weight plates and clips',
        'Helpers (spotters) if lifting heavy',
      ],
      cameraDistance: 'About 2.5–3 m away',
      cameraAngle: 'Side view at hip height',
      cameraPlacement: 'Place the phone to the side so your head, back, hips, knees, and ankles stay in view.',
      startingPosition: 'Stand upright with feet shoulder-width apart, toes slightly out, and back straight.',
      endingPosition: 'Bend your knees and hips smoothly until thighs are near level, then stand tall again.',
      steps: [
        'Warm up with 5 to 10 easy squats and rest 1 minute.',
        'Keep your chest up, heels flat, and knees lined up with toes.',
        'Lower slowly under control, then push firmly back up.',
        'Use a safe set of 3 to 10 clean reps to estimate your 1RM.',
        'Enter the weight lifted and clean reps performed.',
      ],
      safetyPrecautions: [
        'Always set safety bars or use helpers for heavy barbell squats.',
        'Keep your lower back flat and heels planted.',
        'Stop right away if knee, hip, or lower-back pain occurs.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), pp. 254, 350–351, 396',
        'Long Term Athlete Development, p. 52',
      ],
    ),
    StrengthExerciseSpec(
      id: 'calf_raise',
      muscleGroup: 'Calf',
      name: 'Calf Raise',
      summary: 'Checks your lower-leg and ankle pushing strength.',
      equipment: [
        'Flat non-slip floor or low sturdy step',
        'Optional dumbbells or machine weight',
      ],
      cameraDistance: 'About 2–2.5 m away',
      cameraAngle: 'Side view at knee height',
      cameraPlacement: 'Place the phone to the side so your knees, ankles, and feet are clearly visible.',
      startingPosition:
          'Stand tall with knees straight and weight balanced on both feet.',
      endingPosition: 'Rise smoothly onto the balls of your feet, pause briefly, then lower with control.',
      steps: [
        'Do 5 to 10 easy bodyweight raises to warm up your ankles.',
        'Keep your knees straight and body upright.',
        'Lift your heels as high as feels comfortable.',
        'Lower slowly without bouncing at the bottom.',
        'Enter the weight used and clean reps performed.',
      ],
      safetyPrecautions: [
        'Choose a safe weight for 8 to 12 smooth reps.',
        'Use a stable, non-slip surface.',
        'Stop if you feel calf, heel, or Achilles pain.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), p. 396',
        'Introduction to Sports Biomechanics (2nd Ed.), p. 46',
      ],
    ),
    StrengthExerciseSpec(
      id: 'deadlift',
      muscleGroup: 'Back',
      name: 'Deadlift',
      summary: 'Checks your back, hip, and leg lifting strength.',
      equipment: [
        'Barbell with bumper plates and clips',
        'Flat, solid lifting floor',
      ],
      cameraDistance: 'About 2.5–3 m away',
      cameraAngle: 'Side view at hip height',
      cameraPlacement: 'Place the phone to the side so your back line, hips, knees, and feet are visible.',
      startingPosition: 'Stand with feet hip-width apart, bar close to shins, hips back, and back flat.',
      endingPosition: 'Stand all the way up tall by straightening hips and knees together. Do not lean backward.',
      steps: [
        'Warm up with light hip-hinges and 5 easy reps.',
        'Keep the bar close to your legs and your back flat.',
        'Push smoothly through the floor to stand tall.',
        'Push your hips back and lower the bar under control.',
        'Enter the weight lifted and clean reps (3 to 8 reps works best).',
      ],
      safetyPrecautions: [
        'Never lift with a rounded lower back.',
        'Do not jerk the bar off the floor.',
        'Keep others clear of your lifting area.',
      ],
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), pp. 342–343, 396',
        'IAAF Introduction to Coaching',
      ],
    ),
  ];

  static const List<FitnessTestSpec> assessments = [
    FitnessTestSpec(
      id: 'vertical_jump',
      category: 'Explosive Power',
      name: 'Vertical Jump Test',
      shortName: 'Vertical Jump',
      unit: 'cm',
      icon: Icons.arrow_upward_rounded,
      requiresCalibration: false,
      summary: 'Measures how high you can jump straight up from standing.',
      whyItMatters: 'Shows leg power and explosiveness needed for jumping, sprinting, and quick starts.',
      equipment: [
        'Your phone on a stand or leaned against a steady object',
        'A flat, non-slip floor with plenty of ceiling height',
        'Good lighting so your whole body is easy to see',
      ],
      preparation: [
        'Warm up for 3 to 5 minutes with light jogs, squats, and hops.',
        'Wear your regular training shoes.',
        'Clear the area around you so you can land safely.',
      ],
      equipmentSetup: [
        'Place your phone upright on a steady surface at waist height.',
        'Leave about 2.5 to 3.5 m of clear floor between you and the phone.',
        'Check that the floor and space above your head fit inside the screen.',
      ],
      cameraDistance: 'About 2.5–3.5 m away',
      cameraAngle: 'Upright, waist height, facing your full body',
      cameraPlacement: 'Stand your phone upright about 2.5 to 3.5 m away so your whole body from head to both feet stays inside the screen.',
      startingPosition:
          'Stand tall with both feet flat, legs straight, and look forward.',
      endingPosition: 'Jump straight up as high as you can, land softly on both feet, and stand still.',
      liveStartPrompt:
          'Stand still for one second, then jump straight up and land softly.',
      steps: [
        'Set your phone upright about 3 m away and step into view.',
        'Stand tall and still with both feet visible.',
        'Listen for the 3, 2, 1, Go countdown.',
        'Jump straight up as high as you can and land softly on both feet.',
        'Stand still for a second, then tap Finish to see your height.',
      ],
      safetyPrecautions: [
        'Make sure the floor is dry and non-slip.',
        'Check there is enough ceiling space overhead.',
        'Bend your knees softly when you land to protect your joints.',
        'Do not jump if you feel knee, ankle, or back pain.',
      ],
      resultExplanation: 'This shows your estimated jump height based on how long both feet were in the air. Higher numbers mean more leg power.',
      biomechanics: 'Countermovement jump height estimated from flight time: height_cm = (9.81 × t² / 8) × 100. Requires comparable takeoff/landing knee posture and continuous visibility of both ankles and feet.',
      scoringMethod:
          'Jump height in centimetres (cm) estimated from flight time.',
      calibrationNote: 'Keep both feet inside the frame from takeoff through landing for an accurate reading.',
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), p. 256 (Fig. 12.1)',
        'Introduction to Sports Biomechanics (2nd Ed.), pp. 46, 124–129',
      ],
    ),
    FitnessTestSpec(
      id: 'one_rm',
      category: 'Strength',
      name: 'One Repetition Maximum (1RM)',
      shortName: '1RM Strength',
      unit: 'kg',
      icon: Icons.fitness_center_rounded,
      requiresCalibration: false,
      summary:
          'Estimates the heaviest weight you could lift once with good form.',
      whyItMatters: 'Helps you pick safe, effective weights for strength training without risking a risky max attempt.',
      equipment: [
        'Weights and equipment for your chosen exercise',
        'A flat, non-slip floor or bench',
        'A helper (spotter) for heavy barbell lifts',
      ],
      preparation: [
        'Pick one of the 6 exercises below.',
        'Warm up well with light weights before your work set.',
        'Choose a safe weight you can lift cleanly for 3 to 10 reps.',
      ],
      equipmentSetup: [
        'Secure weight plates with collars or clips.',
        'Set safety bars at the right height for squats or bench press.',
        'Place your phone to the side so your working joints are clear.',
      ],
      cameraDistance: 'About 2–3 m away',
      cameraAngle: 'Side view showing the working joints',
      cameraPlacement: 'Place your phone to the side so the camera can check your form during your set.',
      startingPosition: 'Stand or lie in a balanced, comfortable starting posture with a straight back.',
      endingPosition: 'Finish each rep smoothly with full control before entering your weight and reps.',
      liveStartPrompt: 'Perform your clean reps with steady control, then enter your weight and reps.',
      steps: [
        'Choose your exercise and warm up lightly.',
        'Place your phone to the side so your form is visible.',
        'Complete one safe set of 3 to 10 clean repetitions.',
        'Enter the exact weight lifted (kg) and clean reps completed.',
        'Tap Calculate to see your estimated 1RM.',
      ],
      safetyPrecautions: [
        'Always use a spotter for heavy barbell lifts.',
        'Only count reps done with good, controlled form.',
        'Stop immediately if you feel sharp joint or muscle pain.',
        'Remember: the camera checks posture—it cannot measure weight.',
      ],
      resultExplanation: 'This estimates the most weight you could safely lift once based on the weight and reps you entered.',
      biomechanics: 'Estimated using the Epley formula: 1RM = Weight × (1 + Reps / 30). Most accurate for 1–10 clean repetitions.',
      scoringMethod: 'Estimated maximum lift in kilograms (kg).',
      calibrationNote: 'Enter the actual weight lifted (kg) and clean repetitions performed.',
      references: [
        'NSCA Essentials of Strength Training & Conditioning (3rd Ed.), pp. 254, 396',
      ],
    ),
    FitnessTestSpec(
      id: 'sit_and_reach',
      category: 'Flexibility',
      name: 'Sit and Reach Test',
      shortName: 'Sit and Reach',
      unit: 'cm',
      icon: Icons.accessibility_new_rounded,
      requiresCalibration: false,
      summary:
          'Checks how flexible your lower back and back of your thighs are.',
      whyItMatters: 'Good flexibility helps you move smoothly, run faster, and lower the risk of tight-muscle strains.',
      equipment: [
        'A flat floor',
        'A smartphone camera',
        'An optional known-length ruler for reference calibration',
      ],
      preparation: [
        'Warm up gently for 3 to 5 minutes with light leg swings or walking.',
        'Remove shoes so the toe reference plane is clear.',
        'Do not bounce while stretching.',
      ],
      equipmentSetup: [
        'No ruler or box is required for the profile-height-adjusted 3D estimate.',
        'For a stronger physical reference, optionally place a marked ruler flat on the floor along the reach direction.',
        'If using a ruler, align its zero with the plane across your toe tips and keep it in the reach plane.',
        'No Sit-and-Reach box or gym equipment is needed.',
      ],
      cameraDistance: 'Far enough away to show your shoulder, hip, straight legs, feet, and reaching wrists',
      cameraAngle: 'Side view at floor height',
      cameraPlacement: 'Place your phone low and directly to the side so your shoulders, hips, straight legs, feet, and wrists stay visible. Keep the phone fixed.',
      startingPosition: 'Sit on the floor with both legs straight and together, knees straight, toes pointing up, and back upright.',
      endingPosition: 'Reach slowly with both hands together as far forward as comfortable, then briefly hold.',
      liveStartPrompt: 'Sit tall, keep both knees straight, point your toes up, and reach slowly with both hands together.',
      steps: [
        'Sit on the floor with both legs straight and together.',
        'Keep both knees straight and point your toes upwards.',
        'Sit upright with your back straight.',
        'Place both hands together.',
        'Slowly reach forward as far as comfortably possible.',
        'Briefly hold your maximum reach.',
        'The camera tracks your wrists as a hand proxy; it does not track fingertips.',
      ],
      safetyPrecautions: [
        'Never bounce or jerk forward.',
        'Keep knees straight, but do not force painful pressure.',
        'Stop immediately if your lower back or hamstring feels sharp pain.',
      ],
      resultExplanation: 'Shows the maximum held wrist-proxy reach estimate from the plane across your toes. Profile-height scale estimates are low confidence and not physically validated; an optional known-length reference can improve scale.',
      biomechanics: 'Tracks the maximum held wrist midpoint along the 3D hip-to-toe floor axis. The optional profile-height adjustment uses MediaPipe world landmarks; the fallback ruler uses a known length in the movement plane.',
      scoringMethod: 'Maximum held wrist midpoint reach projected onto the horizontal hip-to-toe axis, in estimated or reference-calibrated centimetres.',
      calibrationNote: 'A saved athlete profile height enables an automatic low-confidence 3D estimate. Use the optional ruler reference to improve scale; no accuracy claim is made until validated against physical distances.',
      references: [],
    ),
    FitnessTestSpec(
      id: 'ruler_drop',
      category: 'Reaction Time',
      name: 'Ruler Drop Test',
      shortName: 'Ruler Drop',
      unit: 'ms',
      icon: Icons.bolt_rounded,
      requiresCalibration: true,
      summary: 'Checks how quickly your hand reacts when you see a ruler drop.',
      whyItMatters: 'Fast reactions help you start quickly, catch faster, and respond to unexpected moves in sport.',
      equipment: [
        'A 30 cm or 50 cm plastic or wooden ruler',
        'A partner to drop the ruler unpredictably',
        'A chair or table to rest and steady the forearm',
      ],
      preparation: [
        'Find a bright spot with a plain wall behind your hand.',
        'Rest the forearm comfortably while keeping the hand and ruler in view.',
        'Ask the partner not to give a countdown or immediate release warning.',
      ],
      equipmentSetup: [
        'Hold the ruler vertically while the partner holds and controls the release.',
        'Open the thumb and index finger around the 0 cm starting position without touching or pinching the ruler.',
        'Align the 0 cm end with the top of the open thumb-and-index-finger gap.',
      ],
      cameraDistance: 'About 0.8–1.2 m away',
      cameraAngle: 'Close side view facing your hand',
      cameraPlacement: 'For partner-assisted setup, keep the ruler and catching hand clearly visible.',
      startingPosition: 'Forearm and hand steady, thumb and index finger open around the 0 cm starting position without touching the ruler.',
      endingPosition:
          'Pinch and catch the ruler as quickly as possible, then hold it still and read the catching mark.',
      liveStartPrompt: 'Keep your hand steady at zero. The partner releases the ruler unexpectedly.',
      steps: [
        'Sit or stand upright with the forearm supported and the catching hand relaxed.',
        'Place the thumb and index finger on opposite sides of the ruler at the 0 cm position; do not pinch or touch it.',
        'Have the partner hold the ruler vertically and release it unexpectedly without a countdown or immediate warning.',
        'Catch the falling ruler as quickly as possible with the thumb and index finger.',
        'Keep the ruler in place after the catch and read the centimetre mark aligned with the top of the pinch.',
        'Confirm that the measurement is clear before recording it.',
        'Complete 3 trials and use the average reaction distance.',
      ],
      safetyPrecautions: [
        'Use a lightweight ruler without sharp edges.',
        'Keep the area under the ruler clear.',
      ],
      resultExplanation: 'Shows reaction time calculated from the confirmed ruler catch position. Lower numbers mean faster reactions.',
      biomechanics: 'Reaction time is calculated from catch displacement using free-fall kinematics: t = sqrt(2 × (distance_cm / 100) / 9.81).',
      scoringMethod: 'Average of 3 confirmed ruler-catch distances, reported as average reaction time in milliseconds (ms).',
      calibrationNote: 'Measure the centimetre mark aligned with the catching pinch. Do not record a trial unless the mark can be read and confirmed.',
      references: [
        'Standard Ruler Drop reaction-time protocol (free-fall kinematics)',
        'Introduction to Sports Biomechanics (2nd Ed.), p. 129',
      ],
    ),
    FitnessTestSpec(
      id: 'y_balance',
      category: 'Balance',
      name: 'Y-Balance Test',
      shortName: 'Y-Balance',
      unit: '% LL',
      icon: Icons.balance_rounded,
      requiresCalibration: true,
      summary: 'Checks your balance and control while standing on one leg.',
      whyItMatters: 'Strong single-leg balance helps protect your knees and ankles and improves agility.',
      equipment: [
        '3 strips of floor tape laid out in a Y shape',
        'A measuring tape to measure reach distance and leg length',
        'A flat, non-slip floor',
      ],
      preparation: [
        'Measure your leg length from the front of your hip bone to your inner ankle bone (cm).',
        'Take 1 or 2 gentle practice reaches in each direction.',
        'Keep your hands on your hips the whole time.',
      ],
      equipmentSetup: [
        'Stick 1 tape straight forward and 2 tapes diagonally behind you (forming a Y).',
        'Stand your phone slightly ahead and to the side.',
        'Check that your hips, legs, and feet fit in the camera view.',
      ],
      cameraDistance: 'About 2–3 m away',
      cameraAngle: 'Front-diagonal view showing legs and floor',
      cameraPlacement: 'Place your phone ahead and slightly to the side so both hips, knees, and ankles stay visible.',
      startingPosition: 'Stand steady on one foot at the center of the Y with hands on your hips.',
      endingPosition: 'Lightly tap forward, back-left, and back-right without losing balance, then return to center.',
      liveStartPrompt: 'Balance steady on one leg, keep your hips level, and reach in all three directions.',
      steps: [
        'Balance on one foot at the center with hands on your hips.',
        'Keep your standing heel flat on the floor.',
        'Reach forward smoothly, tap lightly, and return.',
        'Repeat to the back-inside and back-outside lines.',
        'Enter your three reach distances (cm) and leg length (cm).',
      ],
      safetyPrecautions: [
        'Test on a flat, clear, non-slip surface.',
        'Do not put your weight on your reaching foot.',
        'Stop if you feel dizzy or feel ankle, knee, or hip pain.',
      ],
      resultExplanation: 'Shows your combined reach compared to your leg length (% LL). Higher scores show stronger balance and control.',
      biomechanics: 'Composite Score (% LL) = ((Anterior + Posteromedial + Posterolateral) ÷ (3 × Limb Length)) × 100. Live BlazePose monitors pelvic tilt and knee alignment.',
      scoringMethod:
          'Composite balance score as a percentage of leg length (% LL).',
      calibrationNote:
          'Enter your three measured reach distances (cm) and leg length (cm).',
      references: [
        'Standard Y-Balance / Star Excursion protocol',
        'Introduction to Sports Biomechanics (2nd Ed.), pp. 124–129',
      ],
    ),
  ];

  static FitnessTestSpec byId(String id) =>
      assessments.firstWhere((e) => e.id == id);

  static StrengthExerciseSpec exerciseById(String id) =>
      strengthExercises.firstWhere((e) => e.id == id);
}
