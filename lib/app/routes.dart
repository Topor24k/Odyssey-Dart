import 'package:flutter/material.dart';

import '../data/models.dart';
import '../widgets/motion.dart';
import 'community/community_screen.dart';
import 'community/edit_profile_screen.dart';
import 'community/profile_screen.dart';
import 'insights/insights_screen.dart';
import 'legal_screen.dart';
import 'plans/plan_screen.dart';
import 'plans/plans_screen.dart';
import 'schedule/schedule_screen.dart';
import 'stories/stories_screen.dart';
import 'stories/story_screen.dart';

Future<void> openStory(BuildContext context, String storyId) =>
    Navigator.of(context).push(softRoute((_) => StoryScreen(storyId: storyId)));

Future<void> openPlan(BuildContext context, String planId) =>
    Navigator.of(context).push(softRoute((_) => PlanScreen(planId: planId)));

Future<void> openProfile(BuildContext context, Person person) =>
    Navigator.of(context).push(softRoute((_) => ProfileScreen(person: person)));

Future<void> openEditProfile(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const EditProfileScreen()));

Future<void> openLegal(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const LegalScreen()));

Future<void> openCommunity(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const CommunityScreen()));

/// Opens whatever a feed post is.
Future<void> openPost(BuildContext context, Shareable post) => switch (post) {
  Story s => openStory(context, s.id),
  TripPlan p => openPlan(context, p.id),
  _ => Future.value(),
};

Future<void> openStories(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const StoriesScreen()));

Future<void> openPlans(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const PlansScreen()));

Future<void> openSchedule(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const ScheduleScreen()));

Future<void> openInsights(BuildContext context) =>
    Navigator.of(context).push(softRoute((_) => const InsightsScreen()));
