import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/constants.dart';
import 'package:performance_tracker/src/features/Workout/models/advice.model.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/src/features/Coach/models/AiResponse.model.dart';
import 'package:performance_tracker/src/features/Coach/models/coach_server_dto.dart';
import 'package:performance_tracker/src/features/Coach/usecases/coach_server.mcp.dart';

/// Live progress of a coach "act" (advice application). Held in the
/// [CoachClientMcp] singleton so it survives navigation away from the coach
/// page and can be observed by any widget.
class CoachActProgress {
  /// Whether an act is currently running.
  final bool isActing;
  /// Cumulative thinking/answer text streamed from the model.
  final String thinking;
  /// The advice text being applied (used to match the originating chat bubble).
  final String adviceDesc;
  const CoachActProgress({
    required this.isActing,
    this.thinking = '',
    this.adviceDesc = '',
  });
  const CoachActProgress.idle()
      : isActing = false,
        thinking = '',
        adviceDesc = '';

  CoachActProgress copyWith({
    bool? isActing,
    String? thinking,
    String? adviceDesc,
  }) => CoachActProgress(
        isActing: isActing ?? this.isActing,
        thinking: thinking ?? this.thinking,
        adviceDesc: adviceDesc ?? this.adviceDesc,
      );
}

class CoachClientMcp {
  final aiService = locator<AiService>();
  final coachServer = locator<CoachServerMcp>();
  bool adviceClientPipeIsActive = false;

  /// Observable, centralised state of the in-flight act. Survives navigation
  /// because [CoachClientMcp] is a singleton.
  final ValueNotifier<CoachActProgress> actProgress =
      ValueNotifier(const CoachActProgress.idle());
  CancelToken? _actCancelToken;

  bool get isActing => actProgress.value.isActing;
  final stringServerToolDesc = '''
  You are a client who are going to produce an payload your payload structure would look like
  {
    'actions':[
      {
        'tool':'tool name',
        'parameters:'parameter object specific to the tool not an list the object structure would be defined bellow in tool description' 
      }
    ]
  }
  actions should be tools that u will require to achieve a certain task
  Server has tools 
    updateAdvices,
    addRoutine, 
    updateRoutine,
    addWorkout,
    updateWorkout,

  Tool description 

    1 updateAdvices : takes {"advices": [
      {
        "title": "string - short advice title",
        "adviceDesc": "string - detailed advice text",
        "conditions": "string - when or under what conditions this advice applies, or why it worked / didn't work",
        "status": "string - one of onGoing (currently followed), worked (proven to work), notWorked (proven not to work)",
        "category": "string - one of ${AdviceCategory.values.map((c) => c.code).join(', ')} (default TRAINING)"
      }
    ]} NOTE: YOUR RESPONSE PARAMETER FOR THIS TOOL REPLACES ALL OF THE USER'S ADVICES, SO IT MUST CONTAIN THE FULL UPDATED LIST: THE PREVIOUS ADVICES (WITH ANY STATUS CHANGES) ALONG WITH THE NEWLY ADDED ONES

  2 addRoutine : takes parameters {'routineName': string - name for the routine ,'routineDesc' :'short description of routine' ,'newWorkouts':[workout object],'workoutIds':[id of  workouts if they exist (int)]}

  3 updateRoutine : takes parameters {'routineKey' : int - existing id of routine,'newWorkouts':[workout object],'workoutIds':[id of  workouts if they exist (int)]}
  Note : the workout ids list is the updated list that is if any added the workoutIds have the new one along with old ones, in routine order
  newWorkouts is where if the workout doesn't exist in the app u can create one
    Note an workout should not have sets of same kg multiple times since they are for progress tracking if u need to ask user to do multiple sets with same kg update in description that is workout journal
    all keys must have default value if not significant for parsing plus sets value kg is unique for workout meaning the two sets of same value must not exist within a workout
    Workout object structure {
      "name": "String - name of the workout",
      "sets": [
        {
          "value": "Double - Kg unit of set",
          "enabled": "Boolean - whether this set is active"
        }
      ],
      "desc": "String - description of the workout",
      "volumes": [
        {
          "muscleName": "String - name of the muscle group",
          "volume": "Double - training volume of one set for that muscle, between 0 and 1"
        }
      ]
    }
    Note muscleName must be one of ${TRAINABLE_MUSCLES.join(',')}
    Sets' history (reps logged) is recorded by the user only, never send it.
  4 addWorkout takes : {'workout':workout object}

  5 updateWorkout takes : {'workoutId': int id of workout, 'workout': updated workout object } make sure not to remove a set if u dont want user to do
  an set make enabled false. App default workouts can't be renamed or have their volumes changed; their desc is saved as the user's note.
  above tools if 
  NOTE : Your response should be in json and nothing else is required adhere to payload structure at all time
  ''';

  Future<void> coachAct(String desc) async {
    if (adviceClientPipeIsActive == true) {
      Fluttertoast.showToast(
        msg: "An another advice is getting applied wait few moments",
      );
      return;
    }
    adviceClientPipeIsActive = true;
    _actCancelToken = CancelToken();
    actProgress.value = CoachActProgress(isActing: true, adviceDesc: desc);
    try {
      String knowledge = await coachServer.getKnowledgeBase();
      AiChatContent payload = AiChatContent(
        system_instruction: AiChatSegment(
          role: null,
          parts: [ChatPart(text: stringServerToolDesc)],
        ),
        contents: [
          AiChatSegment(
            role: null,
            parts: [
              ChatPart(
                text:
                    "Task : Use tools to make the given description possible $desc knowledge base : $knowledge",
              ),
            ],
          ),
        ],
      );
      // Stream so the coach page can show live thinking, using the dedicated
      // act model so it can be configured independently of the chat model.
      var actModel = await aiService.getSelectedActModel();
      var response = await aiService.getResponseStream2(
        payload,
        modelName: actModel,
        cancelToken: _actCancelToken,
        onProgress: (thoughts, answer) {
          actProgress.value = actProgress.value.copyWith(
            thinking: thoughts.isNotEmpty ? thoughts : answer,
          );
        },
      );
      if (!response.success) {
        // A user-initiated cancel is silent; anything else is a real error.
        if (_actCancelToken?.isCancelled != true) {
          Fluttertoast.showToast(msg: "An error has occur");
        }
        return;
      }
      actProgress.value =
          actProgress.value.copyWith(thinking: "Applying changes…");
      var data = aiService.removeJsonAnnotation(response.message);
      var json = jsonDecode(data);
      var actionList = json["actions"];

      for (var action in actionList) {
        var actionObj = ServerProtocolDTO.fromJson(action);
        await act(actionObj);
      }
      Fluttertoast.showToast(msg: "Advice has been taken");
    } catch (e) {
      Fluttertoast.showToast(msg: "An error has occur");
    } finally {
      adviceClientPipeIsActive = false;
      _actCancelToken = null;
      actProgress.value = const CoachActProgress.idle();
    }
  }

  /// Aborts the in-flight act (if any). The streamed request is torn down.
  void cancelAct() {
    _actCancelToken?.cancel();
  }

  Future<dynamic> act(ServerProtocolDTO received) async {
    final params = received.parameters;
    switch (received.tool) {
      case CoachServerTools.updateAdvices:
        await coachServer.updateAdvices(_parseAdvices(params['advices']));
        return;
      case CoachServerTools.addWorkout:
        await coachServer.addWorkout(_parseWorkout(params['workout']));
        return;
      case CoachServerTools.updateWorkout:
        final id = _parseInt(params['workoutId']);
        if (id == null) return;
        await coachServer.updateWorkout(id, _parseWorkout(params['workout']));
        return;
      case CoachServerTools.addRoutine:
        await coachServer.addRoutine(
          routineName: '${params['routineName'] ?? ''}',
          routineDesc: '${params['routineDesc'] ?? ''}',
          newWorkouts: _parseWorkouts(params['newWorkouts']),
          workoutIds: _parseIds(params['workoutIds']),
        );
        return;
      case CoachServerTools.updateRoutine:
        final id = _parseInt(params['routineKey']);
        if (id == null) return;
        await coachServer.updateRoutine(
          routineKey: id,
          newWorkouts: _parseWorkouts(params['newWorkouts']),
          workoutIds: _parseIds(params['workoutIds']),
        );
        return;
    }
  }

  static int? _parseInt(Object? value) => int.tryParse('$value');

  static List<int> _parseIds(Object? value) => ((value as List<dynamic>?) ?? [])
      .map(_parseInt)
      .whereType<int>()
      .toList();

  static CoachWorkoutSpec _parseWorkout(Object? value) =>
      CoachWorkoutSpec.fromJson(value as Map<String, dynamic>);

  static List<CoachWorkoutSpec> _parseWorkouts(Object? value) =>
      ((value as List<dynamic>?) ?? [])
          .map((w) => CoachWorkoutSpec.fromJson(w as Map<String, dynamic>))
          .toList();

  /// Flat advices `{title, adviceDesc, conditions, status, category}`. The
  /// old grouped format (`{title, type, advices: [...]}` per status) is
  /// accepted too.
  static List<Advice> _parseAdvices(Object? value) {
    final advices = <Advice>[];
    void add(Map<String, dynamic> json, String? groupStatus) {
      final title = '${json['title'] ?? ''}'.trim();
      final desc = '${json['adviceDesc'] ?? json['description'] ?? ''}'.trim();
      if (title.isEmpty || desc.isEmpty) return;
      final statusName = '${json['status'] ?? groupStatus ?? ''}'.trim();
      final conditions = '${json['conditions'] ?? ''}'.trim();
      advices.add(
        Advice(
          title: title,
          adviceDesc: desc,
          conditions: conditions.isEmpty ? '-' : conditions,
          date: DateTime.now(),
          category: AdviceCategory.fromCode('${json['category'] ?? ''}'.trim().toUpperCase()),
          status: AdviceStatus.values
              .where((s) => s.name.toLowerCase() == statusName.toLowerCase())
              .firstOrNull ?? AdviceStatus.onGoing,
        ),
      );
    }

    for (final item in (value as List<dynamic>?) ?? []) {
      final json = item as Map<String, dynamic>;
      if (json['advices'] is List) {
        for (final a in json['advices'] as List<dynamic>) {
          add(a as Map<String, dynamic>, '${json['type'] ?? ''}'.trim());
        }
      } else {
        add(json, null);
      }
    }
    return advices;
  }
}
