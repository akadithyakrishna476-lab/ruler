import 'dart:convert';

import 'package:athletiq/services/api_service.dart';
import 'package:athletiq/services/fitness_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test(
    'vertical jump pose sequence is submitted to the existing analyzer',
    () async {
      final service = FitnessService(
        apiService: ApiService(
          baseUrl: 'http://127.0.0.1:8000',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(
              request.url.path,
              '/api/fitness-assessment/analyze-pose-sequence',
            );
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['test_id'], 'vertical_jump');
            expect(body['detector'], 'mediapipe_android_blazepose');
            expect(body['observations'], isA<List>());
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'result_value': 15.0,
                  'jump_height_cm': 15.0,
                  'flight_time_seconds': 0.35,
                  'assessment_status': 'completed',
                  'unit': 'cm',
                  'ai_assessment': true,
                  'details': {'detected': true},
                },
              }),
              200,
            );
          }),
        ),
      );

      final result = await service.analyzePoseSequenceRemote(
        testId: 'vertical_jump',
        observations: [
          {
            'timestamp_ms': 0,
            'landmarks': {
              'left_ankle': {'x': 0.45, 'y': 0.9},
            },
          },
        ],
      );

      expect(result['jump_height_cm'], 15.0);
      expect(result['flight_time_seconds'], 0.35);
      expect(result['assessment_status'], 'completed');
    },
  );

  test(
    'vertical jump clip is submitted to the video-analysis endpoint',
    () async {
      final service = FitnessService(
        apiService: ApiService(
          baseUrl: 'http://127.0.0.1:8000',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(
              request.url.path,
              '/api/fitness-assessment/analyze-video/vertical-jump',
            );
            expect(
              latin1.decode(request.bodyBytes),
              contains('name="video"; filename="jump.mp4"'),
            );
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'result_value': 15.0,
                  'jump_height_cm': 15.0,
                  'flight_time_seconds': 0.35,
                  'assessment_status': 'completed',
                  'unit': 'cm',
                  'ai_assessment': true,
                  'details': {'detected': true},
                },
              }),
              200,
            );
          }),
        ),
      );

      final result = await service.analyzeVerticalJumpVideo(
        videoBytes: [0, 1, 2],
        fileName: 'jump.mp4',
        contentType: 'video/mp4',
      );

      expect(result['jump_height_cm'], 15.0);
      expect(result['flight_time_seconds'], 0.35);
      expect(result['assessment_status'], 'completed');
    },
  );

  test(
    'Sit and Reach pose sequence sends ruler calibration to FastAPI',
    () async {
      final service = FitnessService(
        apiService: ApiService(
          baseUrl: 'http://127.0.0.1:8000',
          client: MockClient((request) async {
            expect(request.method, 'POST');
            expect(
              request.url.path,
              '/api/fitness-assessment/analyze-sit-and-reach',
            );
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['ruler_zero_x'], 0.4);
            expect(body['ruler_mark_x'], 0.6);
            expect(body['ruler_span_cm'], 10.0);
            expect(body['calibration_anchors'], isA<Map>());
            expect(body['mirror_x'], isFalse);
            expect(body['detector'], 'backend_pose_stream');
            expect(body['observations'], isA<List>());
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'result_value': 6.0,
                  'maximum_reach_cm': 6.0,
                  'assessment_status': 'completed',
                  'unit': 'cm',
                  'calibrated': true,
                  'ai_assessment': true,
                },
              }),
              200,
            );
          }),
        ),
      );

      final result = await service.analyzeSitAndReachPoseSequence(
        observations: [
          {
            'timestamp_ms': 0,
            'landmarks': {
              'left_wrist': {'x': 0.6, 'y': 0.7},
            },
          },
        ],
        rulerZeroX: 0.4,
        rulerMarkX: 0.6,
        rulerSpanCm: 10,
        calibrationAnchors: const {
          'left_ankle': {'x': 0.7, 'y': 0.6},
          'right_ankle': {'x': 0.7, 'y': 0.6},
          'left_foot_index': {'x': 0.8, 'y': 0.7},
          'right_foot_index': {'x': 0.8, 'y': 0.7},
        },
        mirrorX: false,
        detector: 'backend_pose_stream',
      );

      expect(result['maximum_reach_cm'], 6.0);
      expect(result['calibrated'], isTrue);
    },
  );

  test(
    'Sit and Reach video sends ruler calibration as multipart fields',
    () async {
      final service = FitnessService(
        apiService: ApiService(
          baseUrl: 'http://127.0.0.1:8000',
          client: MockClient((request) async {
            expect(
              request.url.path,
              '/api/fitness-assessment/analyze-video/sit-and-reach',
            );
            final body = latin1.decode(request.bodyBytes);
            expect(body, contains('name="ruler_zero_x"\r\n\r\n0.4'));
            expect(body, contains('name="ruler_mark_x"\r\n\r\n0.6'));
            expect(body, contains('name="ruler_span_cm"\r\n\r\n10.0'));
            expect(body, contains('name="calibration_anchors"'));
            expect(body, contains('"left_ankle"'));
            expect(body, contains('name="mirror_x"\r\n\r\nfalse'));
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {'result_value': 6.0, 'unit': 'cm'},
              }),
              200,
            );
          }),
        ),
      );

      final result = await service.analyzeSitAndReachVideo(
        videoBytes: [0, 1, 2],
        fileName: 'reach.mp4',
        contentType: 'video/mp4',
        rulerZeroX: 0.4,
        rulerMarkX: 0.6,
        rulerSpanCm: 10,
        calibrationAnchors: const {
          'left_ankle': {'x': 0.7, 'y': 0.6},
          'right_ankle': {'x': 0.7, 'y': 0.6},
          'left_foot_index': {'x': 0.8, 'y': 0.7},
          'right_foot_index': {'x': 0.8, 'y': 0.7},
        },
        mirrorX: false,
      );

      expect(result['result_value'], 6.0);
    },
  );

  test(
    'Sit and Reach profile estimate omits ruler calibration fields',
    () async {
      final service = FitnessService(
        apiService: ApiService(
          baseUrl: 'http://127.0.0.1:8000',
          client: MockClient((request) async {
            final body = jsonDecode(request.body) as Map<String, dynamic>;
            expect(body['profile_height_cm'], 170.0);
            expect(body.containsKey('ruler_zero_x'), isFalse);
            expect(body.containsKey('ruler_mark_x'), isFalse);
            expect(body.containsKey('ruler_span_cm'), isFalse);
            expect(body.containsKey('calibration_anchors'), isFalse);
            return http.Response(
              jsonEncode({
                'success': true,
                'data': {
                  'result_value': 14.2,
                  'calibrated': false,
                  'measurement_confidence': 'low',
                },
              }),
              200,
            );
          }),
        ),
      );

      final result = await service.analyzeSitAndReachPoseSequence(
        observations: const [],
        profileHeightCm: 170,
        mirrorX: false,
      );

      expect(result['calibrated'], isFalse);
      expect(result['measurement_confidence'], 'low');
    },
  );
}
