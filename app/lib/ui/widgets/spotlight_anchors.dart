import 'package:flutter/widgets.dart';

/// Live widget anchor keys used by Smriti's Cinematic Spotlight Coach-Mark Tour
/// so each walkthrough step punches a glowing spotlight hole around the EXACT
/// real UI feature on screen, auto-scrolls it into view, and aims a pointer at it!
class SpotlightAnchors {
  SpotlightAnchors._();

  // Top AppBar anchors
  static final GlobalKey smritiBrand = GlobalKey(debugLabel: 'spot_brand');
  static final GlobalKey privacyEvalPill = GlobalKey(debugLabel: 'spot_eval_pill');
  static final GlobalKey themeToggle = GlobalKey(debugLabel: 'spot_theme');

  // Tab 1 · Story anchors
  static final GlobalKey heroStage = GlobalKey(debugLabel: 'spot_hero_stage');
  static final GlobalKey heroStylePill = GlobalKey(debugLabel: 'spot_hero_style');
  static final GlobalKey playFilmBtn = GlobalKey(debugLabel: 'spot_play_film');
  static final GlobalKey shareStoryBtn = GlobalKey(debugLabel: 'spot_share_story');
  static final GlobalKey recap14DayBtn = GlobalKey(debugLabel: 'spot_recap_14day');
  static final GlobalKey filterRow = GlobalKey(debugLabel: 'spot_filter_row');
  static final GlobalKey firstMomentCard = GlobalKey(debugLabel: 'spot_first_moment');
  static final GlobalKey dropMemoryFab = GlobalKey(debugLabel: 'spot_drop_fab');

  // Tab 2 · Ask anchors
  static final GlobalKey askMindPill = GlobalKey(debugLabel: 'spot_ask_mind');
  static final GlobalKey askChips = GlobalKey(debugLabel: 'spot_ask_chips');
  static final GlobalKey askInputBar = GlobalKey(debugLabel: 'spot_ask_input');

  // Tab 3 · 3D Galaxy & Checks anchors
  static final GlobalKey galaxyCanvas = GlobalKey(debugLabel: 'spot_galaxy_3d');
  static final GlobalKey galaxyDrawerTabs = GlobalKey(debugLabel: 'spot_galaxy_tabs');

  // Tab 4 · Vault anchors
  static final GlobalKey vaultSyncBtn = GlobalKey(debugLabel: 'spot_vault_sync');
  static final GlobalKey vaultMindsCard = GlobalKey(debugLabel: 'spot_vault_minds');
  static final GlobalKey vaultCaptureCard = GlobalKey(debugLabel: 'spot_vault_capture');
  static final GlobalKey vaultRecordsBtn = GlobalKey(debugLabel: 'spot_vault_records');
}
