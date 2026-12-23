// Settings registry: every page's rows and defaults, and the migrations of legacy keys.

#import "Common/PFBSettings.h"
#import "Support/PFBManager.h"
#import "Support/PFBImportedSounds.h"

NSArray<NSString*>* PFBExploreTabKeys(void) {
    static NSArray<NSString*>* keys;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        keys = @[ @"hide_tab_foryou", @"hide_tab_trending", @"hide_tab_news", @"hide_tab_sports",
                  @"hide_tab_entertainment" ];
    });
    return keys;
}

NSArray<NSString*>* PFBHomeTabKeys(void) {
    return @[ @"hide_for_you", @"hide_following", @"hide_custom_timelines" ];
}

static NSDictionary<NSString*, NSDictionary*>* PFBSettingsPages(void) {
    static NSDictionary<NSString*, NSDictionary*>* pages;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        // Icons are Twitter's, for the rows of the new look: a header's for its group, and one on
        // each row marked opensPage, which that look lists on the page rather than in the sheet.
        pages = @{
            @"general": @{
                @"titleKey": @"MODERN_SETTINGS_LAYOUT_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_LAYOUT_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"GENERAL_GROUP_PRIVACY", @"icon": @"lock_stroke"},
                    @{@"key": @"padlock", @"default": @NO},
                    @{@"key": @"lock_chat", @"default": @NO},
                    @{@"key": @"no_screenshot_detection", @"default": @YES},
                    @{@"type": @"header", @"titleKey": @"GENERAL_GROUP_APP", @"icon": @"device_phone"},
                    @{@"key": @"hide_premium_offer", @"default": @YES},
                    @{@"key": @"show_scroll_indicator", @"default": @NO},
                    @{@"key": @"disable_rtl", @"default": @NO},
                    @{@"key": @"new_twitter_settings", @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"GENERAL_GROUP_LINKS", @"icon": @"link"},
                    @{
                        @"type": @"compactButton",
                        @"key": @"sharing_domain",
                        @"action": @"showSharingDomainPrompt:",
                        @"opensPrompt": @YES,
                        @"prefKeyForSubtitle": @"sharing_domain",
                        @"subtitleDefault": @"x.com"
                    },
                    @{@"key": @"strip_url_tracking", @"default": @YES},
                    @{@"key": @"new_inapp_webview", @"default": @YES},
                    @{@"key": @"always_open_safari", @"default": @NO},
                    @{@"key": @"block_web_ads", @"default": @YES, @"disabledWhen": @"always_open_safari"}
                ]
            },
            @"appearance": @{
                @"titleKey": @"MODERN_SETTINGS_APPEARANCE_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_APPEARANCE_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header",
                      @"titleKey": @"APPEARANCE_GROUP_STYLE",
                      @"icon": @"layers_stroke"},
                    @{
                        @"titleKey": @"INTERFACE_STYLE_TITLE",
                        @"subtitleKey": @"INTERFACE_STYLE_SUBTITLE",
                        @"action": @"showInterfaceStylePicker:",
                        @"type": @"button"
                    },
                    @{@"key": @"tweet_zoom",
                      @"default": @YES,
                      @"disabledUnless": @"enable_liquid_glass"},
                    @{@"key": @"glass_toasts",
                      @"default": @YES},
                    @{@"key": @"hide_scroll_edge_blur",
                      @"default": @YES},
                    @{@"key": @"custom_fonts",
                      @"default": @NO},
                    @{
                        @"type": @"compactButton",
                        @"parentKey": @"custom_fonts",
                        @"key": @"regular_font_button",
                        @"titleKey": @"REGULAR_FONTS_PICKER_OPTION_TITLE",
                        @"action": @"showRegularFontPicker:",
                        @"opensPage": @YES,
                        @"icon": @"text_size",
                        @"prefKeyForSubtitle": @"pfb_font_1",
                        @"subtitleDefaultKey": @"FONT_SYSTEM_DEFAULT_SUBTITLE"
                    },
                    @{
                        @"type": @"compactButton",
                        @"parentKey": @"custom_fonts",
                        @"key": @"bold_font_button",
                        @"titleKey": @"BOLD_FONTS_PICKER_OPTION_TITLE",
                        @"action": @"showBoldFontPicker:",
                        @"opensPage": @YES,
                        @"icon": @"text_bold",
                        @"prefKeyForSubtitle": @"pfb_font_2",
                        @"subtitleDefaultKey": @"FONT_SYSTEM_DEFAULT_SUBTITLE"
                    },
                    @{
                        @"type": @"button",
                        @"parentKey": @"custom_fonts",
                        @"key": @"default_font_button",
                        @"titleKey": @"DEFAULT_FONT_OPTION_TITLE",
                        @"action": @"useDefaultFont:",
                        @"destructive": @YES
                    },
                    @{@"type": @"header",
                      @"titleKey": @"APPEARANCE_GROUP_COLORS",
                      @"icon": @"topic_art"},
                    @{
                        @"titleKey": @"THEME_OPTION_TITLE",
                        @"subtitleKey": @"THEME_OPTION_SUBTITLE",
                        @"action": @"showThemeViewController:",
                        @"opensPage": @YES,
                        @"icon": @"paintbrush_stroke",
                        @"type": @"button"
                    },
                    @{
                        @"titleKey": @"DARK_MODE_STYLE_TITLE",
                        @"subtitleKey": @"DARK_MODE_STYLE_SUBTITLE",
                        @"action": @"showDarkModeStylePicker:",
                        @"type": @"button"
                    },
                    @{@"key": @"tab_bar_theming",
                      @"default": @YES},
                    @{@"key": @"color_twitter_icon_in_top_bar",
                        @"default": @([PFBManager isTwitterBranded])},
                    @{@"key": @"color_pfb_switches",
                        @"default": @NO},
                    @{@"type": @"header",
                      @"titleKey": @"APPEARANCE_GROUP_TAB_BAR",
                      @"icon": @"deck_stroke"},
                    @{
                        @"titleKey": @"CUSTOM_TAB_BAR_OPTION_TITLE",
                        @"subtitleKey": @"CUSTOM_TAB_BAR_OPTION_SUBTITLE",
                        @"action": @"showCustomTabBarVC:",
                        @"opensPage": @YES,
                        @"icon": @"draggable",
                        @"type": @"button"
                    },
                    @{@"key": @"restore_tab_labels",
                      @"default": @NO},
                    @{@"key": @"no_tab_bar_hiding", @"default": @YES},
                    @{@"key": @"show_bottom_fade", @"default": @NO, @"disabledUnless": @"enable_liquid_glass"},
                    @{@"type": @"header", @"titleKey": @"APPEARANCE_GROUP_SIDEBAR"},
                    @{
                        @"titleKey": @"CUSTOM_SIDEBAR_OPTION_TITLE",
                        @"subtitleKey": @"CUSTOM_SIDEBAR_OPTION_SUBTITLE",
                        @"action": @"showSidebarEditor:",
                        @"opensPage": @YES,
                        @"icon": @"grid_stroke",
                        @"type": @"button"
                    }
                ]
            },
            @"timelines": @{
                @"titleKey": @"MODERN_SETTINGS_TIMELINES_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_TIMELINES_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"TIMELINES_GROUP_SUGGESTIONS", @"icon": @"megaphone_stroke"},
                    @{@"key": @"hide_promoted",
                      @"default": @YES},
                    @{@"key": @"hide_timeline_prompts",
                      @"default": @YES},
                    @{@"key": @"hide_who_to_follow",
                      @"default": @YES},
                    @{@"key": @"hide_topics_to_follow",
                      @"default": @YES},
                    @{@"key": @"hide_videos_for_you",
                      @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"TIMELINES_GROUP_CONTENT", @"icon": @"eye_off"},
                    @{
                        @"type": @"button",
                        @"titleKey": @"FILTERS_TITLE",
                        @"subtitleKey": @"FILTERS_DETAIL",
                        @"action": @"showMutedWords:",
                        @"opensPage": @YES,
                        @"icon": @"filter_bars"
                    },
                    @{@"key": @"hide_topics",
                      @"default": @NO},
                    @{@"key": @"hide_verified_tweets",
                      @"default": @NO},
                    @{
                        @"type": @"compactButton",
                        @"key": @"hide_blocked_retweets",
                        @"default": @0,
                        @"titleKey": @"HIDE_BLOCKED_RETWEETS_TITLE",
                        @"menu": @"retweetsMenu"
                    },
                    @{@"key": @"hide_quote_tweets",
                      @"default": @NO},
                    @{@"key": @"hide_ai_tweets",
                      @"default": @NO},
                    @{@"key": @"hide_paid_partnerships",
                      @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"TIMELINES_GROUP_POSITION", @"icon": @"location_stroke"},
                    @{@"key": @"no_jump_back_home", @"default": @YES},
                    @{@"key": @"force_following_tab", @"default": @YES},
                    @{@"key": @"no_focus_lost", @"default": @NO},
                    @{@"key": @"reading_line",
                      @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"TIMELINES_GROUP_HOME", @"icon": @"home_stroke"},
                    @{@"key": @"hide_spaces",
                      @"default": @YES},
                    @{@"key": @"hide_new_tweets_pill",
                      @"default": @NO},
                    @{@"key": @"refresh_fade",
                      @"default": @YES},
                    @{@"key": @"unlimited_timeline_tabs",
                      @"disabledWhen": @"hide_custom_timelines",
                      @"default": @YES},
                    @{
                        @"titleKey": @"EXPLORE_TABS_TITLE",
                        @"subtitleKey": @"HOME_TABS_DETAIL",
                        @"action": @"showHomeTabs:",
                        @"opensPage": @YES,
                        @"icon": @"column_split_stroke",
                        @"type": @"button"
                    }
                ]
            },
            @"tweets": @{
                @"titleKey": @"MODERN_SETTINGS_TWEETS_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_TWEETS_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"TWEETS_GROUP_COMPOSING", @"icon": @"pencil_stroke"},
                    @{@"key": @"hide_tweet_button",
                      @"default": @NO},
                    @{@"key": @"tweet_confirm",
                      @"default": @YES},
                    @{
                        @"type": @"compactButton",
                        @"key": @"undo_tweet_timeout",
                        @"default": @10,
                        @"titleKey": @"UNDO_TWEET_TITLE",
                        @"menu": @"undoTimeoutMenu"
                    },
                    @{
                        @"key": @"send_sound",
                        @"type": @"sound",
                        @"titleKey": @"SEND_SOUND_TITLE",
                        @"soundSlot": @(PFBSoundSlotSend),
                        @"emptyKey": @"SEND_SOUND_NONE"
                    },
                    @{
                        @"type": @"buttonPair",
                        @"key": @"send_sound_actions",
                        @"firstKey": @"SEND_SOUND_IMPORT_ACTION",
                        @"secondKey": @"SEND_SOUND_REMOVE_ACTION",
                        @"firstAction": @"importSound:",
                        @"secondAction": @"removeSound:",
                        @"secondDestructive": @YES,
                        @"soundSlot": @(PFBSoundSlotSend),
                        @"removeTitleKey": @"SEND_SOUND_REMOVE_CONFIRM_TITLE",
                        @"removeMessageKey": @"SEND_SOUND_REMOVE_CONFIRM_MESSAGE"
                    },
                    @{@"type": @"header", @"titleKey": @"TWEETS_GROUP_INTERACTIONS", @"icon": @"heart_stroke"},
                    @{@"key": @"like_confirm",
                      @"default": @YES},
                    @{@"key": @"hide_view_count",
                      @"default": @YES},
                    @{@"key": @"hide_bookmark_button",
                      @"default": @NO},
                    @{@"key": @"hide_downvote_button",
                      @"default": @NO},
                    @{@"key": @"hide_threads",
                      @"default": @YES},
                    @{@"type": @"header", @"titleKey": @"TWEETS_GROUP_DETAILS", @"icon": @"information_circle"},
                    @{@"key": @"restore_reply_context",
                      @"default": @YES},
                    @{
                        @"key": @"show_poll_results",
                        @"default": @YES
                    },
                    @{@"key": @"show_tweet_source",
                      @"default": @NO,
                      @"blockedUnless": @"web_session"},
                    @{@"key": @"show_account_location",
                      @"default": @NO,
                      @"blockedUnless": @"web_session"},
                    @{@"key": @"show_quote_counts",
                      @"default": @YES},
                    @{
                        @"type": @"compactButton",
                        @"key": @"reply_sorting",
                        @"default": @0,
                        @"titleKey": @"REPLY_SORTING_TITLE",
                        @"menu": @"replySortingMenu"
                    },
                    @{@"type": @"header", @"titleKey": @"TWEETS_GROUP_SENSITIVE", @"icon": @"caution_stroke"},
                    @{@"key": @"disable_sensitive_tweet_warnings",
                      @"default": @YES},
                    @{@"key": @"bypass_age_verification",
                      @"default": @YES}
                ]
            },
            @"media_downloads": @{
                @"titleKey": @"MODERN_SETTINGS_MEDIA_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_MEDIA_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"MEDIA_GROUP_DOWNLOADS", @"icon": @"arrow_down_circle_stroke"},
                    @{@"key": @"download_videos",
                      @"default": @YES},
                    @{@"key": @"download_audio",
                      @"default": @NO,
                      @"parentKey": @"download_videos"},
                    @{@"key": @"download_highest_quality",
                      @"default": @NO,
                      @"parentKey": @"download_videos"},
                    @{@"key": @"direct_save",
                      @"default": @NO,
                      @"parentKey": @"download_videos"},
                    @{@"key": @"tweet_to_image",
                      @"default": @YES},
                    @{@"type": @"header", @"titleKey": @"MEDIA_GROUP_PLAYBACK", @"icon": @"play_circle"},
                    @{
                        @"key": @"tap_to_pause",
                        @"default": @YES,
                        @"pillKey": @"video_starts_muted"
                    },
                    @{@"key": @"restore_video_timestamp",
                      @"default": @YES},
                    @{@"key": @"disable_video_captions",
                      @"default": @YES},
                    @{@"key": @"disable_immersive_scroll",
                      @"default": @YES},
                    @{@"key": @"disable_video_docking",
                      @"default": @YES},
                    @{@"key": @"keep_background_audio",
                      @"default": @YES},
                    @{@"key": @"play_videos_once",
                      @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"MEDIA_GROUP_QUALITY", @"icon": @"photos_stroke"},
                    @{@"key": @"auto_highest_load",
                      @"default": @YES},
                    @{@"key": @"enable_image_preloading",
                      @"default": @YES},
                    @{@"key": @"upload_full_hd_videos",
                      @"default": @YES},
                    @{@"type": @"header", @"titleKey": @"MEDIA_GROUP_LAYOUT", @"icon": @"grid_stroke"},
                    @{@"key": @"force_tweet_full_frame",
                      @"default": @YES},
                    @{@"key": @"disable_media_carousel",
                      @"default": @NO},
                    @{@"key": @"hide_made_on_x",
                      @"default": @NO},
                    @{@"key": @"pinch_to_zoom",
                      @"default": @YES}
                ]
            },
            @"profiles": @{
                @"titleKey": @"MODERN_SETTINGS_PROFILES_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_PROFILES_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"PROFILES_GROUP_BEHAVIOR", @"icon": @"follow_plus_stroke"},
                    @{@"key": @"follow_confirm",
                      @"default": @YES},
                    @{@"key": @"expand_bio",
                      @"default": @YES},
                    @{
                        @"key": @"copy_profile_info",
                        @"default": @YES
                    },
                    @{
                        @"key": @"remove_followers",
                        @"default": @YES,
                        @"blockedUnless": @"web_session"
                    },
                    @{@"type": @"header", @"titleKey": @"PROFILES_GROUP_TABS", @"icon": @"column_split_stroke"},
                    @{
                        @"titleKey": @"PROFILE_INITIAL_TAB_TITLE",
                        @"menu": @"profileTabMenu",
                        @"type": @"compactButton"
                    },
                    @{
                        @"key": @"disable_highlights",
                        @"default": @YES
                    },
                    @{
                        @"key": @"disable_articles",
                        @"default": @NO
                    },
                    @{
                        @"key": @"disable_videos_tab",
                        @"default": @NO
                    },
                    @{@"type": @"header", @"titleKey": @"PROFILES_GROUP_INTERFACE", @"icon": @"photo_person_stroke"},
                    @{@"key": @"square_avatars",
                      @"default": @NO},
                    @{
                        @"key": @"hide_blue_verified",
                        @"default": @NO
                    },
                    @{
                        @"key": @"hide_follow_button",
                        @"default": @NO
                    },
                    @{
                        @"key": @"restore_follow_button",
                        @"default": @YES
                    },
                    @{
                        @"key": @"hide_message_button",
                        @"default": @NO
                    }
                ]
            },
            @"search": @{
                @"titleKey": @"MODERN_SETTINGS_SEARCH_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_SEARCH_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"SEARCH_GROUP_SEARCHING", @"icon": @"history"},
                    @{@"key": @"no_history",
                      @"default": @YES},
                    @{@"key": @"advanced_search",
                      @"default": @YES},
                    @{@"type": @"header", @"titleKey": @"SEARCH_GROUP_EXPLORE", @"icon": @"trending_stroke"},
                    @{@"key": @"hide_trend_videos",
                      @"default": @NO},
                    @{@"key": @"hide_explore_all",
                      @"default": @NO},
                    @{@"type": @"header", @"titleKey": @"EXPLORE_TABS_TITLE"},
                    @{
                        @"key": @"explore_tabs",
                        @"titleKey": @"EXPLORE_TABS_TITLE",
                        @"subtitleKey": @"EXPLORE_TABS_SUBTITLE",
                        @"action": @"showExploreTabs:",
                        @"opensPage": @YES,
                        @"icon": @"column_split_stroke",
                        @"type": @"button"
                    }
                ]
            },
            @"messages": @{
                @"titleKey": @"MODERN_SETTINGS_MESSAGES_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_MESSAGES_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"MESSAGES_GROUP_NOTIFICATIONS", @"icon": @"notifications_stroke"},
                    @{@"key": @"hide_notifications", @"default": @YES},
                    @{@"key": @"unified_notifications", @"default": @NO},
                    @{@"key": @"notif_search_bar", @"default": @NO, @"disabledUnless": @"unified_notifications"},
                    @{@"type": @"header", @"titleKey": @"MESSAGES_GROUP_CHAT", @"icon": @"chat_bubble_stroke"},
                    @{
                        @"key": @"hide_suggested_chats",
                        @"default": @YES
                    },
                    @{
                        @"key": @"hide_typing_indicator",
                        @"default": @YES
                    },
                    @{
                        @"key": @"voice_transcription",
                        @"default": @YES
                    },
                    @{
                        @"key": @"download_voice_messages",
                        @"default": @YES
                    },
                    @{
                        @"key": @"voice_note_from_video",
                        @"default": @NO
                    },
                    @{@"type": @"header", @"titleKey": @"MESSAGES_GROUP_GROK", @"icon": @"grok_stroke"},
                    @{
                        @"key": @"hide_grok_analyze",
                        @"default": @YES
                    },
                    @{
                        @"key": @"hide_grok_sidebar",
                        @"default": @YES
                    },
                    @{
                        @"key": @"hide_grok_bot",
                        @"default": @YES
                    },
                    @{
                        @"key": @"hide_grok_create",
                        @"default": @YES
                    },
                    @{
                        @"key": @"disable_auto_translate",
                        @"default": @NO,
                        @"inverted": @YES
                    }
                ]
            },
            @"branding": @{
                @"titleKey": @"MODERN_SETTINGS_BRANDING_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_BRANDING_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"BRANDING_GROUP_LABELS", @"icon": @"quote_stroke"},
                    @{
                        @"key": @"restore_twitter_names",
                        @"default": @([PFBManager isTwitterBranded])
                    },
                    @{
                        @"key": @"refresh_pill_label",
                        @"default": @([PFBManager isTwitterBranded]),
                        @"disabledWhen": @"hide_new_tweets_pill"
                    },
                    @{@"type": @"header", @"titleKey": @"BRANDING_GROUP_CLASSIC", @"icon": @"compose"},
                    @{
                        @"key": @"restore_tweet_button",
                        @"default": @([PFBManager isTwitterBranded]),
                        @"disabledWhen": @"hide_tweet_button"
                    },
                    @{
                        @"key": @"classic_refresh",
                        @"default": @NO
                    },
                    @{
                        @"key": @"restore_refresh_sounds",
                        @"default": @NO
                    },
                    @{
                        @"key": @"refresh_pull_sound",
                        @"type": @"sound",
                        @"titleKey": @"REFRESH_PULL_SOUND_TITLE",
                        @"soundSlot": @(PFBSoundSlotRefreshPull),
                        @"emptyKey": @"REFRESH_SOUND_CLASSIC",
                        @"parentKey": @"restore_refresh_sounds"
                    },
                    @{
                        @"type": @"buttonPair",
                        @"key": @"refresh_pull_sound_actions",
                        @"firstKey": @"SEND_SOUND_IMPORT_ACTION",
                        @"secondKey": @"SEND_SOUND_REMOVE_ACTION",
                        @"firstAction": @"importSound:",
                        @"secondAction": @"removeSound:",
                        @"secondDestructive": @YES,
                        @"soundSlot": @(PFBSoundSlotRefreshPull),
                        @"removeTitleKey": @"REFRESH_SOUND_REMOVE_CONFIRM_TITLE",
                        @"removeMessageKey": @"REFRESH_SOUND_REMOVE_CONFIRM_MESSAGE",
                        @"parentKey": @"restore_refresh_sounds"
                    },
                    @{
                        @"key": @"refresh_end_sound",
                        @"type": @"sound",
                        @"titleKey": @"REFRESH_END_SOUND_TITLE",
                        @"soundSlot": @(PFBSoundSlotRefreshEnd),
                        @"emptyKey": @"REFRESH_SOUND_CLASSIC",
                        @"parentKey": @"restore_refresh_sounds"
                    },
                    @{
                        @"type": @"buttonPair",
                        @"key": @"refresh_end_sound_actions",
                        @"firstKey": @"SEND_SOUND_IMPORT_ACTION",
                        @"secondKey": @"SEND_SOUND_REMOVE_ACTION",
                        @"firstAction": @"importSound:",
                        @"secondAction": @"removeSound:",
                        @"secondDestructive": @YES,
                        @"soundSlot": @(PFBSoundSlotRefreshEnd),
                        @"removeTitleKey": @"REFRESH_SOUND_REMOVE_CONFIRM_TITLE",
                        @"removeMessageKey": @"REFRESH_SOUND_REMOVE_CONFIRM_MESSAGE",
                        @"parentKey": @"restore_refresh_sounds"
                    },
                    @{
                        @"titleKey": @"APP_ICON_TITLE",
                        @"subtitleKey": @"APP_ICON_SUBTITLE",
                        @"action": @"showAppIconViewController:",
                        @"opensPage": @YES,
                        @"icon": @"device_phone",
                        @"type": @"button"
                    }
                ]
            },
            @"lab": @{
                @"titleKey": @"MODERN_SETTINGS_LAB_TITLE",
                @"subtitleKey": @"MODERN_SETTINGS_LAB_SUBTITLE",
                @"settings": @[
                    @{@"type": @"header", @"titleKey": @"LAB_GROUP_SESSION", @"icon": @"globe_stroke"},
                    @{@"type": @"sessionCard", @"key": @"web_session_card"},
                    @{@"key": @"reply_in_webview",
                      @"default": @NO,
                      @"blockedUnless": @"web_session"},

                    @{@"type": @"header", @"titleKey": @"LAB_GROUP_BACKUP", @"icon": @"file_stroke"},
                    @{
                        @"key": @"settings_backup",
                        @"type": @"button",
                        @"titleKey": @"SETTINGS_BACKUP_TITLE",
                        @"subtitleKey": @"SETTINGS_BACKUP_DETAIL"
                    },
                    @{
                        @"type": @"buttonPair",
                        @"key": @"backup_actions",
                        @"firstKey": @"EXPORT_SETTINGS_ACTION",
                        @"secondKey": @"IMPORT_SETTINGS_ACTION",
                        @"firstAction": @"showExportSettings:",
                        @"secondAction": @"showImportSettings:"
                    },
                    @{
                        @"type": @"button",
                        @"key": @"reset_settings",
                        @"titleKey": @"RESET_SETTINGS_TITLE",
                        @"action": @"resetSettings:",
                        @"destructive": @YES
                    },

                    @{@"type": @"header", @"titleKey": @"LAB_GROUP_TOOLS", @"icon": @"debugging"},
                    @{
                        @"key": @"compatibility",
                        @"type": @"compactButton",
                        @"titleKey": @"COMPATIBILITY_TITLE",
                        @"prefKeyForSubtitle": @"pfb_compat_status",
                        @"subtitleDefaultKey": @"COMPATIBILITY_REPORT_DETAIL",
                        @"action": @"showCompatibilityReport:",
                        @"opensPage": @YES,
                        @"icon": @"checkmark_circle"
                    },
                    @{@"key": @"debug_tools",
                      @"default": @NO,
                      @"titleKey": @"COMPATIBILITY_RECORD_TITLE"},
                    @{@"key": @"flex_twitter", @"default": @NO}
                ]
            },
        };
    });
    return pages;
}

static NSDictionary<NSString*, NSDictionary*>* PFBSettingsIndex(void) {
    static NSDictionary<NSString*, NSDictionary*>* index;
    static dispatch_once_t onceToken;
    dispatch_once(&onceToken, ^{
        NSMutableDictionary<NSString*, NSDictionary*>* map =
            [NSMutableDictionary dictionary];
        for (NSDictionary* page in PFBSettingsPages().allValues) {
            for (NSDictionary* setting in page[@"settings"]) {
                NSString* key = setting[@"key"];
                if (key) {
                    map[key] = setting;
                }
            }
        }
        index = [map copy];
    });
    return index;
}

// A legacy key's current name, or nil: color_nfb_switches becomes color_pfb_switches,
// and pfb_ replaces the bhtwitter_, nfb_ and bh_ prefixes.
NSString* PFBCurrentKeyForLegacyKey(NSString* key) {
    if ([key isEqualToString:@"color_nfb_switches"]) {
        return @"color_pfb_switches";
    }
    for (NSString* legacy in @[@"bhtwitter_", @"nfb_", @"bh_"]) {
        if ([key hasPrefix:legacy]) {
            return [@"pfb_" stringByAppendingString:[key substringFromIndex:legacy.length]];
        }
    }
    return nil;
}

id PFBValueWithCurrentKeys(id value) {
    if ([value isKindOfClass:[NSArray class]]) {
        NSMutableArray* items = [NSMutableArray array];
        for (id item in (NSArray*)value) {
            [items addObject:PFBValueWithCurrentKeys(item)];
        }
        return items;
    }
    if (![value isKindOfClass:[NSDictionary class]]) {
        return value;
    }
    NSMutableDictionary* current = [NSMutableDictionary dictionary];
    [(NSDictionary*)value enumerateKeysAndObjectsUsingBlock:^(id key, id object, BOOL* stop) {
        NSString* renamed = [key isKindOfClass:[NSString class]] ? PFBCurrentKeyForLegacyKey(key) : nil;
        current[renamed ?: key] = PFBValueWithCurrentKeys(object);
    }];
    return current;
}

// Moves each legacy key to its current name. Runs at every launch, before any setting is read.
static void PFBMigrateLegacyKeys(void) {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    NSString* domain = NSBundle.mainBundle.bundleIdentifier;
    NSDictionary* stored = domain ? [defaults persistentDomainForName:domain] : nil;
    for (NSString* key in stored) {
        NSString* current = PFBCurrentKeyForLegacyKey(key);
        if (!current) {
            continue;
        }
        if (!stored[current]) {
            [defaults setObject:PFBValueWithCurrentKeys(stored[key]) forKey:current];
        }
        [defaults removeObjectForKey:key];
    }
}

@implementation PFBSettings

#pragma mark - Migration

// Runs the key migrations before any setting is read. The renames below run once and
// carry each value stored under a legacy name over to its current key.
+ (void)load {
    PFBMigrateLegacyKeys();
    [self migrateUndoTweetToggle];
    [self migrateExploreTrendsSplit];
    [self migrateChooseExploreTabs];

    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"pfb_key_migration_v1_done"]) {
        return;
    }

    NSDictionary<NSString*, NSString*>* renamedKeys = @{
        @"dis_rtl": @"disable_rtl",
        @"showScollIndicator": @"show_scroll_indicator",
        @"en_font": @"custom_fonts",
        @"dw_v": @"download_videos",
        @"video_layer_caption": @"disable_video_captions",
        @"autoHighestLoad": @"auto_highest_load",
        @"follow_con": @"follow_confirm",
        @"CopyProfileInfo": @"copy_profile_info",
        @"disableArticles": @"disable_articles",
        @"disableHighlights": @"disable_highlights",
        @"TweetToImage": @"tweet_to_image",
        @"like_con": @"like_confirm",
        @"tweet_con": @"tweet_confirm",
        @"disableSensitiveTweetWarnings": @"disable_sensitive_tweet_warnings",
        @"no_his": @"no_history",
        @"openInBrowser": @"always_open_safari",
        @"reply_sorting_enabled": @"reply_sorting",
        @"ios_in_app_article_webview_enabled": @"new_inapp_webview",
        @"tweet_url_host": @"sharing_domain",
    };

    // These legacy names double as Twitter's own feature-switch keys: the value is
    // copied across and the original key is left in place.
    NSSet<NSString*>* sharedWithTwitter = [NSSet setWithArray:@[
        @"reply_sorting_enabled",
        @"ios_in_app_article_webview_enabled",
    ]];

    [renamedKeys enumerateKeysAndObjectsUsingBlock:^(
                     NSString* oldKey, NSString* newKey, BOOL* stop) {
        id value = [defaults objectForKey:oldKey];
        if (value == nil) {
            return;
        }
        if ([defaults objectForKey:newKey] == nil) {
            [defaults setObject:value forKey:newKey];
        }
        if (![sharedWithTwitter containsObject:oldKey]) {
            [defaults removeObjectForKey:oldKey];
        }
    }];

    [defaults setBool:YES forKey:@"pfb_key_migration_v1_done"];
}

// Runs once: a stored hide_trends = YES becomes choose_explore_tabs on and
// hide_explore_all off when any Explore tab is struck, the reverse when none is;
// hide_trends is then removed.
+ (void)migrateExploreTrendsSplit {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"pfb_explore_split_migration_done"]) {
        return;
    }
    id stored = [defaults objectForKey:@"hide_trends"];
    if (stored != nil && [stored boolValue]) {
        BOOL anyTabStruck = NO;
        for (NSString* tabKey in PFBExploreTabKeys()) {
            if ([self boolForKey:tabKey]) {
                anyTabStruck = YES;
                break;
            }
        }
        [defaults setBool:anyTabStruck forKey:@"choose_explore_tabs"];
        [defaults setBool:!anyTabStruck forKey:@"hide_explore_all"];
    }
    [defaults removeObjectForKey:@"hide_trends"];
    [defaults setBool:YES forKey:@"pfb_explore_split_migration_done"];
}

// Runs once: Choose tabs left the settings for the Tabs page, where the tabs stored are the choice.
// A stored choose_explore_tabs = NO had every tab shown, so each tab is stored shown; the key is then
// removed.
+ (void)migrateChooseExploreTabs {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    id stored = [defaults objectForKey:@"choose_explore_tabs"];
    if (!stored) {
        return;
    }
    if (![stored boolValue]) {
        for (NSString* tabKey in PFBExploreTabKeys()) {
            [defaults setBool:NO forKey:tabKey];
        }
    }
    [defaults removeObjectForKey:@"choose_explore_tabs"];
}

// Runs once: a stored undo_tweet = NO becomes undo_tweet_timeout = 0, which means
// off, unless a timeout is already stored; undo_tweet is then removed.
+ (void)migrateUndoTweetToggle {
    NSUserDefaults* defaults = [NSUserDefaults standardUserDefaults];
    if ([defaults boolForKey:@"pfb_undo_timeout_migration_done"]) {
        return;
    }

    id oldToggle = [defaults objectForKey:@"undo_tweet"];
    if (oldToggle != nil && ![oldToggle boolValue] &&
        [defaults objectForKey:@"undo_tweet_timeout"] == nil) {
        [defaults setInteger:0 forKey:@"undo_tweet_timeout"];
    }
    [defaults removeObjectForKey:@"undo_tweet"];
    [defaults setBool:YES forKey:@"pfb_undo_timeout_migration_done"];
}

#pragma mark - Accessors

+ (NSArray<NSDictionary*>*)settingsForPage:(NSString*)pageKey {
    return pageKey ? PFBSettingsPages()[pageKey][@"settings"] : nil;
}

+ (NSString*)titleKeyForPage:(NSString*)pageKey {
    return pageKey ? PFBSettingsPages()[pageKey][@"titleKey"] : nil;
}

+ (NSString*)subtitleKeyForPage:(NSString*)pageKey {
    return pageKey ? PFBSettingsPages()[pageKey][@"subtitleKey"] : nil;
}

+ (NSDictionary*)settingForKey:(NSString*)key {
    return key ? PFBSettingsIndex()[key] : nil;
}

// Defaults for keys no registry row carries as its own: set from a keyless row, a pill or
// a Tabs page. Without an entry here settingForKey: returns nil and the fallback reads
// @"default" from nil, yielding NO or 0 by accident rather than by decision.
static NSDictionary* PFBKeylessDefaults(void) {
    static NSDictionary* map = nil;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        map = @{
            @"enable_liquid_glass": @YES,
            // No row shows it: the rebuilt glass tab bar stays off.
            @"custom_glass_tab_bar": @NO,
            // Picked from a keyless row: 0 is the System style and the Default tab.
            @"dark_mode_style": @0,
            @"profile_initial_tab": @0,
            // Carried by a pill rather than a row of its own, so the registry
            // holds no default for it.
            @"video_starts_muted": @YES,
            // Carried by the Tabs pages, same reason. Only those that default to
            // YES are named; the rest default to NO on their own.
            @"hide_tab_trending": @YES,
            @"hide_tab_entertainment": @YES,
            @"hide_custom_timelines": @YES,
        };
    });
    return map;
}

// The declared default for a key: its registry row when it has one, otherwise
// the table above.
+ (id)declaredDefaultForKey:(NSString*)key {
    id row = [self settingForKey:key][@"default"];
    return row ?: PFBKeylessDefaults()[key];
}

// A stored value that cannot be read as a flag or a number, such as an array restored from
// a malformed backup, counts as unset.
+ (BOOL)boolForKey:(NSString*)key {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if ([value respondsToSelector:@selector(boolValue)]) {
        return [value boolValue];
    }
    return [[self declaredDefaultForKey:key] boolValue];
}

+ (NSInteger)integerForKey:(NSString*)key {
    id value = [[NSUserDefaults standardUserDefaults] objectForKey:key];
    if ([value respondsToSelector:@selector(integerValue)]) {
        return [value integerValue];
    }
    return [[self declaredDefaultForKey:key] integerValue];
}

+ (NSArray<NSString*>*)allOptionKeys {
    NSMutableArray<NSString*>* keys = [NSMutableArray array];
    for (NSDictionary* page in PFBSettingsPages().allValues) {
        for (NSDictionary* setting in page[@"settings"]) {
            NSMutableArray<NSString*>* rowKeys = [NSMutableArray array];
            if (setting[@"key"]) {
                [rowKeys addObject:setting[@"key"]];
            }
            if (setting[@"pillKey"]) {
                [rowKeys addObject:setting[@"pillKey"]];
            }
            for (NSString* key in rowKeys) {
                if (![keys containsObject:key]) {
                    [keys addObject:key];
                }
            }
        }
    }
    [keys addObjectsFromArray:PFBExploreTabKeys()];
    [keys addObjectsFromArray:PFBHomeTabKeys()];
    return keys;
}

@end
