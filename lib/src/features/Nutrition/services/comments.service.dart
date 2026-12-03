import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:performance_tracker/DI.dart';
import 'package:performance_tracker/core/models/day.model.dart';
import 'package:performance_tracker/core/models/food.model.dart';
import 'package:performance_tracker/core/models/user.model.dart';
import 'package:performance_tracker/core/services/ai.service.dart';
import 'package:performance_tracker/core/services/day.service.dart';
import 'package:performance_tracker/core/services/user.service.data.dart';
import 'package:performance_tracker/core/services/userGoals.service.dart';

/// The AI comment summarisers: the day greeting, macro and micro analysis.
enum CommentKind { diet, macro, micro }

/// A comment being generated, and the [Day] it is generated on.
class _InFlightComment {
  final Day day;
  final Future<GeneratedComment?> future;
  _InFlightComment(this.day, this.future);
}

class CommentsService {
  /// Keys ([CommentKind] + date) of the comments being generated right now.
  /// Held in this singleton (in memory, not persisted) so a generation keeps
  /// running when the user navigates away, and its widget picks it back up
  /// (spinner, then the comment) when they return.
  final ValueNotifier<Set<String>> generating = ValueNotifier(const {});
  final Map<String, _InFlightComment> _inFlight = {};

  final aiService = locator<AiService>();
  final dayService = locator<DayService>();
  final userGoalService = locator<UserGoalsService>();
  final userService = locator<UserService>();
  final TIME_DIFF_TRIGGER_MINUTES = 60;
  final CAL_DIFF_TRIGGER = 500;
  final CONTEXT_LIMIT_DAYS = 7;
  String userAccountCreatedDate = "";
  User? user;
  CommentsService()
  {
    Future.microtask(
      ()async
      {
        try {
          user = await userService.getUserData();
          userAccountCreatedDate = "${user!.createdAt}";
        } catch (_) {
          // Only extra context for the AI; fine to go without.
        }
      }
    );
  }
  
  String _key(CommentKind kind, Day day) =>
      "${kind.name}:${dayService.getDateString(day.dayTime)}";

  /// Whether the [kind] comment of [day] is being generated.
  bool isGenerating(CommentKind kind, Day day) =>
      _inFlight.containsKey(_key(kind, day));

  /// Runs [generate] for the [kind] comment of [day] unless one is already in
  /// flight for that day, in which case the caller joins it. A joining caller
  /// may hold a different [Day] object for the same date (the page was rebuilt
  /// and refetched it), so the result is copied onto that object too.
  Future<GeneratedComment?> _track(
    CommentKind kind,
    Day day,
    Future<GeneratedComment?> Function() generate,
  ) {
    final key = _key(kind, day);
    final existing = _inFlight[key];
    if (existing != null) {
      return existing.future.then((comment) {
        _adoptComment(kind, existing.day, day);
        return comment;
      });
    }
    final future = generate().whenComplete(() {
      _inFlight.remove(key);
      generating.value = {..._inFlight.keys};
    });
    _inFlight[key] = _InFlightComment(day, future);
    generating.value = {..._inFlight.keys};
    return future;
  }

  /// Copies the [kind] comment generated on [from] to [to].
  void _adoptComment(CommentKind kind, Day from, Day to) {
    if (identical(from, to)) return;
    final comments = from.comments;
    if (comments == null) return;
    to.comments ??= DayComments();
    switch (kind) {
      case CommentKind.diet:
        to.comments!.overallDietComments = comments.overallDietComments;
      case CommentKind.macro:
        to.comments!.macroNutrientsComments = comments.macroNutrientsComments;
      case CommentKind.micro:
        to.comments!.microNutrientsComments = comments.microNutrientsComments;
    }
  }

  /// The user's goal for [day]: the goal period it falls in (else the active
  /// goal) and that day's maintenance calories.
  Future<String> _goalDescription(Day day) async
  {
    final user = await userService.getUserData();
    final goal = await userGoalService.getGoalForDate(day.dayTime) ??
        await userGoalService.getActiveGoal();
    final maintenance = dayService.getMaintenanceCalories(day, user);
    return "User is currently at ${user.weight}kg and has a goal to reach ${goal.targetWeight}kg Todays target calories is ${userGoalService.getCalorieTarget(user, goal, maintenance).round()}";
  }

  Future<GeneratedComment?> setDietComments(Day day) =>
      _track(CommentKind.diet, day, () => _setDietComments(day));

  Future<GeneratedComment?> _setDietComments(Day day) async
  {
    var previousComment = day.comments?.overallDietComments;
    if(previousComment == null)
    {
      if(dayService.getDateString(day.dayTime)!=dayService.getDateString(DateTime.now()) )
      {
        return null;
      }
      var genComment =  await _generateDietComment(day);
      if(genComment == null)
      {
        return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
      }
      day.comments ??=  DayComments();
      day.comments!.overallDietComments = genComment;
      await dayService.saveDayComments(day);
      return genComment;
    }
    else
    {
      MacroNutrients currentMacroStructure = dayService.getDaysCalories(day);
      MacroNutrients prevMacroStructure = previousComment.macrosAtGenTime;
      double calDiff = (currentMacroStructure.calories - prevMacroStructure.calories).abs();

      if(calDiff < CAL_DIFF_TRIGGER)
      {
        return previousComment;
      }
      else
      {
        var genComment = await _generateDietComment(day);
        if(genComment == null)
        {
          return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
        }
        day.comments!.overallDietComments = genComment;
        await dayService.saveDayComments(day);
        return genComment;

      }
    }
  }

  Future<GeneratedComment?> _generateDietComment(Day day) async
  {
    String contextInformation = '';
    var currMacro = dayService.getDaysCalories(day);
    var currMacroStructure = currMacro.toJson();
    String todayMacroStructure = "${dayService.getDateString(day.dayTime)} : ${jsonEncode(currMacroStructure)}";
    // The previous days, in one request, most recent first (as before).
    try {
      final pastDays = await dayService.getDaysInRange(
        day.dayTime.subtract(Duration(days: CONTEXT_LIMIT_DAYS - 1)),
        day.dayTime.subtract(const Duration(days: 1)),
        includeEmpty: true,
      );
      for (final currDay in pastDays.reversed) {
        String macroStructureOnTheDay = jsonEncode(dayService.getDaysCalories(currDay).toJson());
        contextInformation+="${dayService.getDateString(currDay.dayTime)} : $macroStructureOnTheDay";
      }
    } catch (_) {
      // Past days are only extra context; comment on today without them.
    }

    const String instructions = '''
    You are a diet coach
    Your responsibility 
    1. Greet user (good morning etc based on the current time)
    2. Comment on users macro Nutrients that they have taken for the day
    3. Comment on past days performance compliment or provide support 
    Note 
    1. DO NOT USE ANY MARK DOWN ANNOTATIONS (** **)
    2. THE RESPONSE SHOULD LOOK LIKE A TEXT MESSAGE (Keep it short , like a funny caring friend not too short not too long)
    3. use emojis 
    4. Dont have to include calorie count and other things specific things in your response unless user asks for it
    5. An empty context information or gaps in them mean user has not been tracking consistently or the user has recently created the account
    ''';
    String prompt = '''
    Today is ${DateTime.now()},
    User created the account on $userAccountCreatedDate,
    Day on which user has provided to comment on is ${day.dayTime},
    Users macro structure till now $todayMacroStructure,
    Users past day context $contextInformation
    ''';
    var response = await aiService.getResponse(prompt, instructions);
    if(!response.success)
    {
      return null;
    }
    var resString = response.message; 
    GeneratedComment genComment = GeneratedComment(comment: resString, timeOfGeneration: DateTime.now(), macrosAtGenTime: currMacro);
    return genComment;
  }

  Future<GeneratedComment?> setMacroComments(Day day) =>
      _track(CommentKind.macro, day, () => _setMacroComments(day));

  Future<GeneratedComment?> _setMacroComments(Day day) async
  {
    var previousComment = day.comments?.macroNutrientsComments;

    if(previousComment == null)
    {
      if(dayService.getDateString(day.dayTime)!=dayService.getDateString(DateTime.now()) )
      {
        return null;
      }
      var genComment =  await _generateMacroComment(day);
      if(genComment == null)
      {
        return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
      }
      day.comments ??=  DayComments();
      day.comments!.macroNutrientsComments = genComment;
      await dayService.saveDayComments(day);
      return genComment;
    }
    else
    {
      MacroNutrients currentMacroStructure = dayService.getDaysCalories(day);
      MacroNutrients prevMacroStructure = previousComment.macrosAtGenTime;
      String currentMacroSignature = jsonEncode(currentMacroStructure);
      String prevMacroSignature = jsonEncode(prevMacroStructure);

      if(currentMacroSignature == prevMacroSignature)
      {
        return previousComment;
      }
      else
      {
        var genComment = await _generateMacroComment(day);
        if(genComment == null)
        {
          return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
        }
        day.comments!.macroNutrientsComments = genComment;
        await dayService.saveDayComments(day);
        return genComment;

      }
    }
  }

  Future<GeneratedComment?> _generateMacroComment(Day day) async
  {
    const String instruction = '''
    Your responsibilities 
    1 analyze users macro distribution 
    2 provide tips and tricks on how user can improve and achieve their goal
    3 suggest foods that help user to achieve their goal and health
    Note
    1. DO NOT USE ANY MARK DOWN ANNOTATIONS (** **)
    2. THE RESPONSE SHOULD LOOK LIKE A TEXT MESSAGE (Keep it short , like a funny caring friend not too short not too long)
    3. use emojis 
    4. Dont have to include calorie count and other things specific things in your response unless user asks for it
    5. An empty context information or gaps in them mean user has not been tracking consistently or the user has recently created the account
    6. FOCUS ON THE MACRO NUTRIENT PROFILE ONLY FOR THIS RESPONSE
    ''';
    MacroNutrients currentMacroStructure = dayService.getDaysCalories(day);
    String currentMacroSignature = jsonEncode(currentMacroStructure);
    String prompt = '''
    Users goal is ${await _goalDescription(day)},
    User has an macro structure as follows $currentMacroSignature 
    Suggest user foods that help them to achieve their goal and health
    ''';
    var responseObject = await aiService.getResponse(prompt, instruction);
    if(!responseObject.success)
    {
      return null;
    }
    var resString = responseObject.message; 
    GeneratedComment genComment = GeneratedComment(comment: resString, timeOfGeneration: DateTime.now(), macrosAtGenTime: currentMacroStructure);
    return genComment;
  }

  Future<GeneratedComment?> setMicroComments(Day day, Map<String, MeasuredUnit> microMap) =>
      _track(CommentKind.micro, day, () => _setMicroComments(day, microMap));

  Future<GeneratedComment?> _setMicroComments(Day day,Map<String, MeasuredUnit> microMap) async
  {
    var previousComment = day.comments?.microNutrientsComments;
    if(previousComment == null)
    {
      if(dayService.getDateString(day.dayTime)!=dayService.getDateString(DateTime.now()) )
      {
        return null;
      }
      var genComment =  await _generateMicroComment(day,microMap);
      if(genComment == null)
      {
        return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
      }
      day.comments ??=  DayComments();
      day.comments!.microNutrientsComments = genComment;
      await dayService.saveDayComments(day);
      return genComment;
    }
    else
    {
      MacroNutrients currentMacroStructure = dayService.getDaysCalories(day);
      MacroNutrients prevMacroStructure = previousComment.macrosAtGenTime;
      String currentMacroSignature = jsonEncode(currentMacroStructure);
      String prevMacroSignature = jsonEncode(prevMacroStructure);

      if(currentMacroSignature == prevMacroSignature)
      {
        return previousComment;
      }
      else
      {
        var genComment = await _generateMicroComment(day,microMap);
        if(genComment == null)
        {
          return GeneratedComment(comment: 'Sorry, I am not able to respond now. Please try again later.', timeOfGeneration: DateTime.now(), macrosAtGenTime: MacroNutrients( 0, 0,  0, 0,0));
        }
        day.comments!.microNutrientsComments = genComment;
        await dayService.saveDayComments(day);
        return genComment;

      }
    }
  }

   Future<GeneratedComment?> _generateMicroComment(Day day , Map<String, MeasuredUnit> microMap) async
  {
    const String instruction = '''
    Your responsibilities 
    1 analyze users micro nutrient distribution 
    2 provide tips and tricks on how user can improve and achieve their goal
    3 suggest foods that help user to achieve their goal and health
    Note
    1. DO NOT USE ANY MARK DOWN ANNOTATIONS (** **)
    2. THE RESPONSE SHOULD LOOK LIKE A TEXT MESSAGE (Keep it short , like a funny caring friend not too short not too long)
    3. use emojis 
    4. Dont have to include calorie count and other things specific things in your response unless user asks for it
    5. An empty context information or gaps in them mean user has not been tracking consistently or the user has recently created the account
    6. FOCUS ON THE MICRO NUTRIENT PROFILE ONLY FOR THIS RESPONSE
    ''';
    MacroNutrients currentMacroStructure = dayService.getDaysCalories(day);

    String currentMicroSignature = _convertMicroMapToString(microMap);
    
    String prompt = '''
    Users goal is ${await _goalDescription(day)},
    User has an micro structure as follows $currentMicroSignature 
    Suggest user foods that help them to achieve their goal and health
    ''';
    var responseObject = await aiService.getResponse(prompt, instruction);
    if(!responseObject.success)
    {
      return null;
    }
    var resString = responseObject.message; 
    GeneratedComment genComment = GeneratedComment(comment: resString, timeOfGeneration: DateTime.now(), macrosAtGenTime: currentMacroStructure);
    return genComment;
  }


  _convertMicroMapToString(Map<String, MeasuredUnit> microMap)
  {
    String res= '';

    for (var micro in microMap.entries) {
      res+='''${micro.key}:{ value:${micro.value.value},unit:${micro.value.unit}}\n,''';
    }
    return res;
  }
}