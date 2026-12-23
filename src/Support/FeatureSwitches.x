// Feature-switch answers and account gates, the web login in place of the native login
// screens, and the side menu's panel list.

#import "Support/HookHelpers.h"
#import "Sideload/PFBWebLoginViewController.h"
#import "Features/Appearance/Sidebar/PFBSidebarItems.h"

// While set, -isSubscribedTo: (below) reports the account's genuine
// subscription state instead of the forced premium tiers, so paths that need
// the real status can read through the unlock.
static __thread BOOL ReportGenuineSubscription = NO;

// While set, the custom-navigation tab gates (below) report their real values,
// so callers can tell genuinely-held panels from ones only unlocked for the tab
// pool.
static __thread BOOL ReportGenuineTabGates = NO;

BOOL PFBAccountIsGenuinelyPremium(void) {
    if (![NSThread isMainThread]) {
        static dispatch_once_t offMain;
        dispatch_once(&offMain, ^{
          dispatch_async(dispatch_get_main_queue(), ^{
              PFBCompatMeasure(@"premium check", @"account read off the main thread", 2);
          });
        });
    }
    Class hostClass = objc_getClass("T1HostViewController");
    if (![(id)hostClass respondsToSelector:@selector(sharedHostViewController)]) {
        return NO;
    }
    id host = ((id (*)(id, SEL))objc_msgSend)(
        (id)hostClass, @selector(sharedHostViewController));
    if (![host respondsToSelector:@selector(currentAccount)]) {
        return NO;
    }
    id account = ((id (*)(id, SEL))objc_msgSend)(host, @selector(currentAccount));
    if (![account respondsToSelector:@selector(isPremiumTierUser)]) {
        return NO;
    }

    BOOL saved = ReportGenuineSubscription;
    ReportGenuineSubscription = YES;
    BOOL premium =
        ((BOOL (*)(id, SEL))objc_msgSend)(account, @selector(isPremiumTierUser));
    ReportGenuineSubscription = saved;
    return premium;
}

// MARK: - Feature switch overrides

// Whether a switch drives a Grok Bot promotion. Twitter reads a placement's switch only
// once the upsells switch is on, and the banners' only for the Ask Grok button under a
// post, so the upsells switch alone proves the option.
static BOOL pfbIsGrokBotSwitch(NSString* key) {
    if (![key hasPrefix:@"grok_ios_grok_bot_"]) {
        return NO;
    }
    static NSSet<NSString*>* keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      keys = [NSSet setWithArray:@[
          @"grok_ios_grok_bot_upsells_enabled", @"grok_ios_grok_bot_sidebar_enabled",
          @"grok_ios_grok_bot_preset_enabled", @"grok_ios_grok_bot_post_cta_enabled",
          @"grok_ios_grok_bot_reply_cta_enabled"
      ]];
    });
    return [keys containsObject:key];
}

// Every key FeatureSwitchOverrideValueForKey answers, by name or by family, so the many
// switches it leaves alone return before its comparisons. A key it answers is listed here too.
static BOOL pfbSwitchIsAnswered(NSString* key) {
    static NSSet<NSString*>* keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      keys = [NSSet setWithArray:@[
          @"app_customization_custom_primary_color_enabled",
          @"ios_liquid_glass_redesign_enabled", @"xchat_liquid_glass_convo_header_enabled",
          @"ios_liquid_glass_tab_bar_no_highlights_enabled",
          @"ios_liquid_glass_post_zoom_enabled",
          @"hometimeline_pinned_tabs_topics_enabled",
          @"hometimeline_pinned_tabs_generic_timelines_enabled",
          @"hometimeline_pinned_tabs_limit",
          @"hometimeline_pinned_tabs_management_pinnedsection_inline_limit",
          @"edit_tweet_ga_composition_enabled", @"edit_tweet_pdp_dialog_enabled",
          @"app_launch_animated_launch_screen_enabled",
          @"ios_home_timeline_logo_pull_to_refresh_enabled",
          @"grok_translations_bio_inline_translation_is_enabled",
          @"grok_translations_bio_translation_is_enabled",
          @"grok_translations_post_inline_translation_is_enabled",
          @"grok_translations_post_translation_is_enabled",
          @"grok_translations_community_note_translation_is_enabled",
          @"grok_translations_poll_translation_is_enabled",
          @"grok_translations_post_auto_translation_is_enabled",
          @"grok_translations_bio_auto_translation_is_enabled",
          @"grok_translations_community_note_auto_translation_is_enabled",
          @"grok_translations_notification_auto_translation_is_enabled",
          @"grok_translations_immersive_auto_translate_is_enabled",
          @"grok_ask_grok_button_under_post_focal_enabled",
          @"grok_ask_grok_button_under_post_preview_enabled",
          @"grok_edit_with_grok_button_under_post_focal_enabled",
          @"grok_edit_with_grok_button_under_post_preview_enabled",
          @"ios_composer_grok_button_enabled", @"grok_composer_imagine_is_enabled",
          @"grok_timeline_video_imagine_menu_is_enabled",
          @"grok_ios_edit_photo_post_button_enabled", @"grok_ios_imagine_2_cta_enabled",
          @"grok_ios_imagine_2_render_card_enabled",
          @"grok_ios_author_view_analyze_button_via_backend_enabled",
          @"ios_ui_inline_actions_grok_replaces_view_count_enabled",
          @"grok_ios_profile_summary_enabled",
          @"post_about_hide_grok_pills_enabled", @"post_about_grok_features_enabled",
          @"xchat_ask_grok_enabled", @"grok_explain_text_selection_ask_grok_enabled",
          @"xchat_cold_inbox_suggestions_count",
          @"home_timeline_non_sticky_tab_on_new_session_enabled",
          @"home_timeline_foreground_refresh_min_background_seconds",
          @"articles_timeline_profile_tab_enabled", @"highlights_tweets_tab_ui_enabled",
          @"grok_settings_age_restriction_enabled",
          @"wcl_unified_cards_likely_open_link_prefetch_enabled",
          @"reply_sorting_enabled",
          @"ios_tweet_detail_overflow_in_navigation_enabled",
          @"ios_tweet_detail_conversation_context_removal_enabled",
          @"ios_ui_multi_media_carousel_enabled",
          @"ios_ui_multi_media_carousel_avatar_avoidance_enabled",
          @"ios_ui_quote_tweet_multi_media_carousel_enabled",
          @"ios_tav_default_closed_captions_enabled",
          @"ios_tav_immersive_vod_raised_max_resolution_enabled",
          @"ios_audio_transcription_subtitles_vod_enabled",
          @"xchat_voice_messages_transcription_enabled",
          @"ios_tav_video_prefetch_range", @"ios_tav_video_prefetch_batch_size",
          @"ios_tav_video_prefetch_videos_kept_in_cache",
          @"ios_tab_bar_default_show_profile", @"ios_tab_bar_default_show_communities",
          @"voice_rooms_consumption_enabled", @"communities_enable_explore_tab",
          @"subscriptions_inapp_grok", @"ai_trends_ios_enable_news_tab", @"c9s_tab_visibility",
          @"subscriptions_premium_hub_enabled", @"recruiting_global_jobs_hub_enabled",
          @"ios_dash_connect_max_followings_count", @"premium_business_ios_nav_promo_enabled",
          @"ios_in_app_article_webview_enabled",
          @"immersive_video_auto_advance_duration_threshold",
          @"ssp_ads_spotlight", @"ssp_ads_spotlight_client_only_integration",
          @"ssp_ads_spotlight_client_only_integration_preload", @"ssp_ads_home_enabled",
          @"ssp_ads_home_client_only_integration", @"ssp_ads_profile",
          @"ssp_ads_profile_client_only_integration_enabled", @"ssp_ads_immersive",
          @"ssp_ads_immersive_client_only_integration", @"ssp_ads_tweet_details",
          @"ssp_ads_tweet_details_client_only_integration",
          @"wtf_device_follow_nudge_turn_off_reactive_blending_enabled",
          @"subscriptions_gating_bypass",
          @"ios_profile_analytics_upsell_enabled",
          @"ios_profile_analytics_upsell_possible_enabled",
          @"ios_profile_upgrade_upsell_enabled", @"ios_profile_upgrade_upsell_swapper_enabled",
          @"ios_profile_visitor_upsell_enabled", @"subscriptions_upsells_get_verified_profile",
          @"subscriptions_upsells_reply_boost_popup_enabled",
          @"subscriptions_upsells_post_analytics_enabled",
          @"grok_ios_upsell_spend_limit_card_disabled",
          @"longform_notetweets_composer_upsell_enabled",
          @"longform_notetweets_composer_auto_upsell_enabled",
          @"subscriptions_cta_on_replies_enabled", @"super_follow_upsell_sticky_button_enabled",
          @"subscriptions_new_paywall_enabled", @"subscriptions_offers_promotional_enabled",
          @"subscriptions_gifting_premium_enabled",
          @"subscriptions_gifting_premium_intro_copy_enabled",
          @"ios_notifications_blue_verified_introductory_offer_visible",
          @"ios_notifications_blue_verified_introductory_offer_prefix_visible",
          @"dash_items_download_grok_enabled",
          @"ios_tweet_promote_button_enabled", @"ios_tweet_promote_button_timeline_enabled",
          @"ios_tweet_promote_button_in_tweet_composer_enabled",
          @"ios_tweet_promote_button_in_overflow_menu_enabled",
          @"ios_tweet_promote_button_in_focal_top_toolbar_enabled",
          @"ios_tweet_promote_button_in_focal_bottom_toolbar_enabled",
          @"ios_tweet_promote_button_in_focal_top_analytics_enabled",
          @"ios_tweet_promote_button_in_post_analytics_enabled",
          @"ios_tweet_promote_button_boost_again_in_top_toolbar_enabled",
          @"ios_tweet_promote_button_sent_tweet_toast_enabled",
          @"ios_tweet_promote_button_third_party_boost_enabled",
          @"thirdparty_boost_author_view_button_enabled",
          @"creator_studio_nav_enabled", @"creator_monetization_dashboard_enabled",
          @"complat_app_transaction_on_cart_enabled"
      ]];
    });
    return [keys containsObject:key] || pfbIsGrokBotSwitch(key) ||
           [key hasPrefix:@"ios_age_assurance"] ||
           ([key hasPrefix:@"ios_button_layout_fix"] && [key hasSuffix:@"_enabled"]);
}

static NSNumber* FeatureSwitchOverrideValueForKey(NSString* key) {
    if (![key isKindOfClass:[NSString class]]) {
        return nil;
    }
    PFBCompatNoteSettingRead(key);
    if (!pfbSwitchIsAnswered(key)) {
        return nil;
    }
    // Twitter's premium color themes, unlocked so the accent picked is applied
    // everywhere (links, buttons, highlights) by Twitter itself.
    if ([key isEqualToString:@"app_customization_custom_primary_color_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_premium_unlock, @"premium colors unlocked");
        return @YES;
    }

    // Twitter's own Liquid Glass redesign, with its bar geometry, opens on this switch
    // alone: it follows Visual style, so Classic keeps it closed.
    if ([key isEqualToString:@"ios_liquid_glass_redesign_enabled"] ||
        [key isEqualToString:@"xchat_liquid_glass_convo_header_enabled"]) {
        return PFBNativeGlassSwitchValue() ? @YES : @NO;
    }

    // From Twitter 12.50, this switch takes the highlights off the Liquid Glass tab bar,
    // and the accent color with them. It stays off.
    if ([key isEqualToString:@"ios_liquid_glass_tab_bar_no_highlights_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_accent_color, @"glass tab highlights kept");
        return @NO;
    }

    // A Tweet opened from a tab's first screen grows out of its place in the list rather than
    // sliding in. Twitter asks at each opening, and only under its Liquid Glass navigation.
    if ([key isEqualToString:@"ios_liquid_glass_post_zoom_enabled"]) {
        if ([PFBSettings boolForKey:@"tweet_zoom"]) {
            PFBCOMPAT_ACTION(PFBCompat_tweet_zoom, @"zoom allowed");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_tweet_zoom, @"read by Twitter");
        return @NO;
    }

    // Grok Bot, a separate app, is promoted from the side menu, the home timeline, the
    // presets, the tab icon and banners under posts and replies, each behind its own switch.
    if (pfbIsGrokBotSwitch(key)) {
        if ([key isEqualToString:@"grok_ios_grok_bot_upsells_enabled"]) {
            PFBCompatReach(PFBCompatPath_grok_bot_upsells);
        }
        if ([PFBSettings boolForKey:@"hide_grok_bot"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_bot, @"Grok Bot promotion off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_bot, @"read by Twitter");
        return nil;
    }

    // Two switches meet here. Hiding always wins, since with the strip gone the tab
    // options are moot. Otherwise unlimited_timeline_tabs unlocks every tab type and
    // lifts the pin limit, or returns nil for Twitter's own server values.
    if ([key isEqualToString:@"hometimeline_pinned_tabs_topics_enabled"] ||
        [key isEqualToString:@"hometimeline_pinned_tabs_generic_timelines_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_custom_timelines"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_custom_timelines, @"pinned tab gate off");
            PFBCOMPAT_OBSERVE(PFBCompat_unlimited_timeline_tabs, @"read by Twitter, Hide custom timelines answers first");
            return @NO;
        }
        if ([PFBSettings boolForKey:@"unlimited_timeline_tabs"]) {
            PFBCOMPAT_ACTION(PFBCompat_unlimited_timeline_tabs, @"every tab type allowed");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_unlimited_timeline_tabs, @"read by Twitter");
        return nil;
    }

    if ([key isEqualToString:@"hometimeline_pinned_tabs_limit"] ||
        [key isEqualToString:@"hometimeline_pinned_tabs_management_pinnedsection_"
                             @"inline_limit"]) {
        if ([PFBSettings boolForKey:@"hide_custom_timelines"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_custom_timelines, @"pin limit 0");
            PFBCOMPAT_OBSERVE(PFBCompat_unlimited_timeline_tabs, @"read by Twitter, Hide custom timelines answers first");
            return @0;
        }
        if ([PFBSettings boolForKey:@"unlimited_timeline_tabs"]) {
            PFBCOMPAT_ACTION(PFBCompat_unlimited_timeline_tabs, @"pin limit lifted");
            return @100;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_unlimited_timeline_tabs, @"read by Twitter");
        return nil;
    }

    // Edit Tweet
    if ([key isEqualToString:@"edit_tweet_ga_composition_enabled"] ||
        [key isEqualToString:@"edit_tweet_pdp_dialog_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_edit_tweet, @"edit allowed");
        return @YES;
    }

    // Restore the animated launch screen (AppLifecycle.x strips its X-shaped
    // reveal mask)
    if ([key isEqualToString:@"app_launch_animated_launch_screen_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_launch_screen, @"animated launch screen kept");
        return @YES;
    }

    // Translate button: Twitter's translation entry on posts, bios, Community Notes and
    // polls, on for every account.
    if ([key isEqualToString:
                 @"grok_translations_bio_inline_translation_is_enabled"] ||
        [key isEqualToString:@"grok_translations_bio_translation_is_enabled"] ||
        [key isEqualToString:
                 @"grok_translations_post_inline_translation_is_enabled"] ||
        [key isEqualToString:@"grok_translations_post_translation_is_enabled"] ||
        [key isEqualToString:
                 @"grok_translations_community_note_translation_is_enabled"] ||
        [key isEqualToString:@"grok_translations_poll_translation_is_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_grok_translation, @"translate allowed");
        return @YES;
    }

    // Checked before the per-language preference, so turning these off stops all
    // auto translation while manual translate stays.
    if ([key isEqualToString:
                 @"grok_translations_post_auto_translation_is_enabled"] ||
        [key isEqualToString:
                 @"grok_translations_bio_auto_translation_is_enabled"] ||
        [key isEqualToString:@"grok_translations_community_note_auto_translation_"
                             @"is_enabled"] ||
        [key isEqualToString:
                 @"grok_translations_notification_auto_translation_is_enabled"] ||
        [key isEqualToString:
                 @"grok_translations_immersive_auto_translate_is_enabled"]) {
        if ([PFBSettings boolForKey:@"disable_auto_translate"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_auto_translate, @"auto translation off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_auto_translate, @"read by Twitter");
        return nil;
    }

    // Grok buttons
    if ([key isEqualToString:@"grok_ask_grok_button_under_post_focal_enabled"] ||
        [key
            isEqualToString:@"grok_ask_grok_button_under_post_preview_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Ask Grok button off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    if ([key isEqualToString:
                 @"grok_edit_with_grok_button_under_post_focal_enabled"] ||
        [key isEqualToString:
                 @"grok_edit_with_grok_button_under_post_preview_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_create"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_create, @"Grok creation tool off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_create, @"read by Twitter");
        return nil;
    }

    // Grok creation surfaces: the composer's Grok and Imagine entries, the Imagine menu on
    // videos, Edit with Grok on photo posts, and the Imagine call to action and card.
    if ([key isEqualToString:@"ios_composer_grok_button_enabled"] ||
        [key isEqualToString:@"grok_composer_imagine_is_enabled"] ||
        [key isEqualToString:@"grok_timeline_video_imagine_menu_is_enabled"] ||
        [key isEqualToString:@"grok_ios_edit_photo_post_button_enabled"] ||
        [key isEqualToString:@"grok_ios_imagine_2_cta_enabled"] ||
        [key isEqualToString:@"grok_ios_imagine_2_render_card_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_create"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_create, @"Grok creation tool off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_create, @"read by Twitter");
        return nil;
    }

    // Disguised switch family for the Grok edit-photo and create-own buttons,
    // read only by Grok.GrokFeatureAccess.
    if ([key hasPrefix:@"ios_button_layout_fix"] && [key hasSuffix:@"_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_create"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_create, @"Grok creation tool off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_create, @"read by Twitter");
        return nil;
    }

    // Grok analyze: every show decision on a Tweet gates on this backend switch
    // before reading the Tweet's own flag.
    if ([key isEqualToString:
                 @"grok_ios_author_view_analyze_button_via_backend_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Grok analyze off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // This switch gives Grok's button the view count's place under a Tweet. With the button
    // hidden, that place would stay empty.
    if ([key isEqualToString:@"ios_ui_inline_actions_grok_replaces_view_count_enabled"]) {
        PFBCompatReach(PFBCompatPath_grok_view_count);
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"view count kept in its place");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // The profile header's analyze (summary) button bottoms out in this switch on
    // both header variants, one of which reads it through a direct Swift call.
    if ([key isEqualToString:@"grok_ios_profile_summary_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Grok analyze off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // The "About this post" menu's Grok pills ("Ask Grok", "Is this true?",
    // "Explain this"): Twitter's own switch hides them when on, so it is forced on.
    if ([key isEqualToString:@"post_about_hide_grok_pills_enabled"]) {
        PFBCompatReach(PFBCompatPath_grok_post_menu);
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Grok pills off in the post menu");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // The same menu's summary of the post, above the pills, behind its own switch.
    if ([key isEqualToString:@"post_about_grok_features_enabled"]) {
        PFBCompatReach(PFBCompatPath_grok_post_menu);
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Grok summary off in the post menu");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // Ask Grok inside a chat and in the menu of selected text, each behind its own switch.
    if ([key isEqualToString:@"xchat_ask_grok_enabled"] ||
        [key isEqualToString:@"grok_explain_text_selection_ask_grok_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_grok_analyze"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_grok_analyze, @"Ask Grok off in chats and selected text");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_analyze, @"read by Twitter");
        return nil;
    }

    // How many people an empty Chat inbox suggests, read by Chat from its own store
    // (hooked below).
    if ([key isEqualToString:@"xchat_cold_inbox_suggestions_count"]) {
        if ([PFBSettings boolForKey:@"hide_suggested_chats"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_suggested_chats, @"suggested chats off");
            return @0;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_suggested_chats, @"read by Twitter");
        return nil;
    }

    // Which tab Home opens on: the choice natively survives 12 hours, then a new
    // session snaps back to For you. Answering NO removes the expiry; off, nothing
    // is answered and the native rule applies.
    if ([key isEqualToString:@"home_timeline_non_sticky_tab_on_new_session_enabled"]) {
        if ([PFBSettings boolForKey:@"force_following_tab"]) {
            PFBCOMPAT_ACTION(PFBCompat_force_following_tab, @"Home kept on its tab");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_force_following_tab, @"read by Twitter");
        return nil;
    }

    // How long the app must stay in the background before Home refreshes on its
    // return. Ten years keeps the timeline where it was; off, the native delay.
    if ([key isEqualToString:@"home_timeline_foreground_refresh_min_background_seconds"]) {
        if ([PFBSettings boolForKey:@"no_focus_lost"]) {
            PFBCOMPAT_ACTION(PFBCompat_no_focus_lost, @"return refresh held");
            return @(315360000.0);
        }
        PFBCOMPAT_OBSERVE(PFBCompat_no_focus_lost, @"read by Twitter");
        return nil;
    }

    // Profile tabs
    if ([key isEqualToString:@"articles_timeline_profile_tab_enabled"]) {
        if ([PFBSettings boolForKey:@"disable_articles"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_articles, @"Articles tab off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_articles, @"read by Twitter");
        return nil;
    }

    if ([key isEqualToString:@"highlights_tweets_tab_ui_enabled"]) {
        if ([PFBSettings boolForKey:@"disable_highlights"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_highlights, @"Highlights tab off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_highlights, @"read by Twitter");
        return nil;
    }

    // Age verification bypass
    if ([key hasPrefix:@"ios_age_assurance"] ||
        [key isEqualToString:@"grok_settings_age_restriction_enabled"]) {
        if ([PFBSettings boolForKey:@"bypass_age_verification"]) {
            PFBCOMPAT_ACTION(PFBCompat_bypass_age_verification, @"age check skipped");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_bypass_age_verification, @"read by Twitter");
        return nil;
    }

    // Full links: no card link fetched before a tap.
    if ([key isEqualToString:@"wcl_unified_cards_likely_open_link_prefetch_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_expand_tco_links, @"link tracking switch off");
        return @NO;
    }

    // A Tweet's page: the sort control stays, so a conversation's order can
    // change from the one Sort replies opened it in.
    if ([key isEqualToString:@"reply_sorting_enabled"]) {
        return @YES;
    }

    // Classic Tweet page: the overflow menu stays on the Tweet, not in the navigation bar.
    if ([key
            isEqualToString:@"ios_tweet_detail_overflow_in_navigation_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_classic_tweet_detail, @"overflow kept in place");
        return @NO;
    }

    if ([key isEqualToString:
                 @"ios_tweet_detail_conversation_context_removal_enabled"]) {
        if ([PFBSettings boolForKey:@"restore_reply_context"]) {
            PFBCOMPAT_ACTION(PFBCompat_restore_reply_context, @"reply context kept");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_restore_reply_context, @"read by Twitter");
        return nil;
    }

    // The carousel is Twitter's newer layout for several photos in one Tweet;
    // NO on all three keys brings back the grid, quoted Tweets included.
    if ([key isEqualToString:@"ios_ui_multi_media_carousel_enabled"] ||
        [key isEqualToString:@"ios_ui_multi_media_carousel_avatar_avoidance_enabled"] ||
        [key isEqualToString:@"ios_ui_quote_tweet_multi_media_carousel_enabled"]) {
        if ([PFBSettings boolForKey:@"disable_media_carousel"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_media_carousel, @"media grid kept");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_media_carousel, @"read by Twitter");
        return nil;
    }

    // Video captions
    if ([key isEqualToString:@"ios_tav_default_closed_captions_enabled"] ||
        [key isEqualToString:@"ios_audio_transcription_subtitles_vod_enabled"]) {
        if ([PFBSettings boolForKey:@"disable_video_captions"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_video_captions, @"captions off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_video_captions, @"read by Twitter");
        return nil;
    }

    // Classic refresh: Home's logo stays still and the pull-to-refresh circle comes back.
    if ([key isEqualToString:@"ios_home_timeline_logo_pull_to_refresh_enabled"]) {
        if ([PFBSettings boolForKey:@"classic_refresh"]) {
            PFBCOMPAT_ACTION(PFBCompat_classic_refresh, @"logo refresh off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_classic_refresh, @"read by Twitter");
        return nil;
    }

    // Voice notes: the transcript is rendered under the waveform, so a message
    // can be read instead of played.
    if ([key isEqualToString:@"xchat_voice_messages_transcription_enabled"]) {
        if ([PFBSettings boolForKey:@"voice_transcription"]) {
            PFBCOMPAT_ACTION(PFBCompat_voice_transcription, @"transcript shown");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_voice_transcription, @"read by Twitter");
        return nil;
    }

    // Preload media, video half: Twitter's own prefetcher looks four Tweets ahead,
    // loads two videos at a time and keeps two in cache.
    NSNumber* prefetch = [key isEqualToString:@"ios_tav_video_prefetch_range"]                  ? @4
                         : [key isEqualToString:@"ios_tav_video_prefetch_batch_size"]           ? @2
                         : [key isEqualToString:@"ios_tav_video_prefetch_videos_kept_in_cache"] ? @2
                                                                                                : nil;
    if (prefetch) {
        if ([PFBSettings boolForKey:@"enable_image_preloading"]) {
            PFBCOMPAT_ACTION(PFBCompat_enable_image_preloading, @"video prefetch set");
            return prefetch;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_enable_image_preloading, @"read by Twitter");
        return nil;
    }

    // Twitter caps a full-screen video at 1.33 times its size on screen: 720p for a wide video
    // on an upright phone. This switch raises the cap to 1080p.
    if ([key isEqualToString:@"ios_tav_immersive_vod_raised_max_resolution_enabled"]) {
        PFBCompatReach(PFBCompatPath_full_screen_video);
        if ([PFBSettings boolForKey:@"auto_highest_load"]) {
            PFBCOMPAT_ACTION(PFBCompat_auto_highest_load, @"full-screen video cap raised");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_auto_highest_load, @"read by Twitter");
        return nil;
    }

    // Per-panel tab gates, forced on so every panel exists for the editor to offer.
    // The tab bar hook keeps them out of the bar and the dash spoof below keeps them
    // out of the side drawer.
    if ([key isEqualToString:@"ios_tab_bar_default_show_profile"] ||
        [key isEqualToString:@"ios_tab_bar_default_show_communities"]) {
        return @YES;
    }

    // Spaces, Communities-in-Explore and Grok are enabled outright for every
    // account (Custom Navigation needs their panels to exist).
    if ([key isEqualToString:@"voice_rooms_consumption_enabled"] ||
        [key isEqualToString:@"communities_enable_explore_tab"] ||
        [key isEqualToString:@"subscriptions_inapp_grok"]) {
        return @YES;
    }

    // The Explore News tab's server gate is forced on unconditionally: Custom
    // Navigation needs the panel to exist, and the Explore remap requires a stable
    // five-tab population.
    if ([key isEqualToString:@"ai_trends_ios_enable_news_tab"]) {
        return @YES;
    }

    // 0 hides the Communities tab, 1 is contextual-only; anything else shows it.
    if ([key isEqualToString:@"c9s_tab_visibility"]) {
        return @2;
    }

    if (!ReportGenuineTabGates) {
        if ([key isEqualToString:@"subscriptions_premium_hub_enabled"] ||
            [key isEqualToString:@"recruiting_global_jobs_hub_enabled"]) {
            return @YES;
        }
    }

    // Follow as set on the Menu page: its builder reads no tab list, only this ceiling on the
    // accounts followed, read for the drawer alone; under 1, no Follow item.
    if ([key isEqualToString:@"ios_dash_connect_max_followings_count"]) {
        BOOL shown = ![PFBSidebarItems isHidden:22];
        PFBCOMPAT_ACTION(PFBCompat_customize_sidebar, shown ? @"Follow shown" : @"Follow hidden");
        return shown ? @1000000000 : @0;
    }

    // Business shown on the Menu page: its drawer item and Twitter's other reader of this
    // switch, isBusinessPromoNavEnabled, both see it on.
    if ([key isEqualToString:@"premium_business_ios_nav_promo_enabled"] && ![PFBSidebarItems isHidden:21]) {
        PFBCOMPAT_ACTION(PFBCompat_customize_sidebar, @"Business shown");
        return @YES;
    }

    // In-app article webview
    if ([key isEqualToString:@"ios_in_app_article_webview_enabled"]) {
        if ([PFBSettings boolForKey:@"new_inapp_webview"]) {
            PFBCOMPAT_ACTION(PFBCompat_new_inapp_webview, @"new browser on");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_new_inapp_webview, @"read by Twitter");
        return @NO;
    }

    // A negative threshold disables immersive auto-advance and removes its row
    // from the player's settings sheet.
    if ([key
            isEqualToString:@"immersive_video_auto_advance_duration_threshold"]) {
        if ([PFBSettings boolForKey:@"disable_immersive_scroll"]) {
            PFBCOMPAT_ACTION(PFBCompat_disable_immersive_scroll, @"auto-advance off");
            return @(-1);
        }
        PFBCOMPAT_OBSERVE(PFBCompat_disable_immersive_scroll, @"read by Twitter");
        return nil;
    }

    if ([key isEqualToString:@"ssp_ads_spotlight"] ||
        [key isEqualToString:@"ssp_ads_spotlight_client_only_integration"] ||
        [key isEqualToString:
                 @"ssp_ads_spotlight_client_only_integration_preload"] ||
        [key isEqualToString:@"ssp_ads_home_enabled"] ||
        [key isEqualToString:@"ssp_ads_home_client_only_integration"] ||
        [key isEqualToString:@"ssp_ads_profile"] ||
        [key isEqualToString:
                 @"ssp_ads_profile_client_only_integration_enabled"] ||
        [key isEqualToString:@"ssp_ads_immersive"] ||
        [key isEqualToString:@"ssp_ads_immersive_client_only_integration"] ||
        [key isEqualToString:@"ssp_ads_tweet_details"] ||
        [key isEqualToString:
                 @"ssp_ads_tweet_details_client_only_integration"]) {
        if ([PFBSettings boolForKey:@"hide_promoted"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_promoted, @"ad slot off");
            return @NO;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_promoted, @"read by Twitter");
        return nil;
    }

    // Reactive blending: likes and follows make the timeline request fresh
    // who-to-follow suggestions and splice them in; this switch turns it off.
    if ([key isEqualToString:@"wtf_device_follow_nudge_turn_off_reactive_blending_enabled"]) {
        if ([PFBSettings boolForKey:@"hide_who_to_follow"]) {
            PFBCOMPAT_ACTION(PFBCompat_hide_who_to_follow, @"follow suggestions off");
            return @YES;
        }
        PFBCOMPAT_OBSERVE(PFBCompat_hide_who_to_follow, @"read by Twitter");
        return nil;
    }

    // Premium features gate on subscriptions_enabled || (gating bypass && premium
    // tier).
    if ([key isEqualToString:@"subscriptions_gating_bypass"]) {
        PFBCOMPAT_ACTION(PFBCompat_premium_unlock, @"premium gate opened");
        return @YES;
    }

    // Premium and verification offers, under Hide Premium prompts. Not all gate on
    // !isPremiumTierUser, so every offer surface is answered here; off, Twitter's own values stand.
    if ([key isEqualToString:@"ios_profile_analytics_upsell_enabled"] ||
        [key isEqualToString:@"ios_profile_analytics_upsell_possible_enabled"] ||
        [key isEqualToString:@"ios_profile_upgrade_upsell_enabled"] ||
        [key isEqualToString:@"ios_profile_upgrade_upsell_swapper_enabled"] ||
        [key isEqualToString:@"ios_profile_visitor_upsell_enabled"] ||
        [key isEqualToString:@"subscriptions_upsells_get_verified_profile"] ||
        [key
            isEqualToString:@"subscriptions_upsells_reply_boost_popup_enabled"] ||
        [key isEqualToString:@"subscriptions_upsells_post_analytics_enabled"] ||
        [key isEqualToString:@"longform_notetweets_composer_upsell_enabled"] ||
        [key isEqualToString:
                 @"longform_notetweets_composer_auto_upsell_enabled"] ||
        [key isEqualToString:@"subscriptions_cta_on_replies_enabled"] ||
        [key isEqualToString:@"super_follow_upsell_sticky_button_enabled"] ||
        [key isEqualToString:@"subscriptions_new_paywall_enabled"] ||
        [key isEqualToString:@"subscriptions_offers_promotional_enabled"] ||
        [key isEqualToString:@"subscriptions_gifting_premium_enabled"] ||
        [key isEqualToString:
                 @"subscriptions_gifting_premium_intro_copy_enabled"] ||
        [key isEqualToString:
                 @"ios_notifications_blue_verified_introductory_offer_visible"] ||
        [key isEqualToString:@"ios_notifications_blue_verified_introductory_"
                             @"offer_prefix_visible"] ||
        [key isEqualToString:@"dash_items_download_grok_enabled"]) {
        if (![PFBSettings boolForKey:@"hide_premium_offer"]) {
            PFBCOMPAT_OBSERVE(PFBCompat_hide_premium_offer, @"Premium offer switch read");
            return nil;
        }
        PFBCOMPAT_ACTION(PFBCompat_hide_premium_offer, @"Premium offer off");
        return @NO;
    }

    // Grok's spend-limit card, an offer to buy more, is left out when its switch reads YES.
    if ([key isEqualToString:@"grok_ios_upsell_spend_limit_card_disabled"]) {
        if (![PFBSettings boolForKey:@"hide_premium_offer"]) {
            PFBCOMPAT_OBSERVE(PFBCompat_hide_premium_offer, @"Premium offer switch read");
            return nil;
        }
        PFBCOMPAT_ACTION(PFBCompat_hide_premium_offer, @"Grok spend-limit card off");
        return @YES;
    }

    // Boost (quick promote) button and its upsells. Each placement reads its own
    // switch rather than the root one, so all of them are disabled.
    if ([key isEqualToString:@"ios_tweet_promote_button_enabled"] ||
        [key isEqualToString:@"ios_tweet_promote_button_timeline_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_tweet_composer_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_overflow_menu_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_focal_top_toolbar_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_focal_bottom_toolbar_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_focal_top_analytics_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_in_post_analytics_enabled"] ||
        [key
            isEqualToString:
                @"ios_tweet_promote_button_boost_again_in_top_toolbar_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_sent_tweet_toast_enabled"] ||
        [key isEqualToString:
                 @"ios_tweet_promote_button_third_party_boost_enabled"] ||
        [key isEqualToString:@"thirdparty_boost_author_view_button_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_hide_upsells, @"Boost button off");
        return @NO;
    }

    // The Premium cart's App Store purchase check, which can ask again and again to sign
    // in to the App Store while the cart loads.
    if ([key isEqualToString:@"complat_app_transaction_on_cart_enabled"]) {
        PFBCOMPAT_ACTION(PFBCompat_hide_upsells, @"App Store check on the cart off");
        return @NO;
    }

    // The Monetization entries gate purely on this switch with no premium check: kept for a
    // real subscriber, hidden behind the spoof.
    if ([key isEqualToString:@"creator_monetization_dashboard_enabled"] && !PFBAccountIsGenuinelyPremium()) {
        return @NO;
    }

    // Creator Studio shown on the Menu page; Twitter reads this switch for the drawer alone.
    if ([key isEqualToString:@"creator_studio_nav_enabled"] && ![PFBSidebarItems isHidden:12]) {
        PFBCOMPAT_ACTION(PFBCompat_customize_sidebar, @"Creator Studio shown");
        return @YES;
    }

    return nil;
}

// Every feature switch facade but Chat's bottoms out in TFSFeatureSwitches, but instances
// can be wrapped in TFSInstrumentedFeatureSwitches, which implements its own
// typed getters, so both classes need the same hooks.

%hook TFSFeatureSwitches

- (BOOL)boolForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.boolValue : %orig;
}

- (NSInteger)integerForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.integerValue : %orig;
}

- (NSNumber*)numberForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ?: %orig;
}

- (id)rawValueForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ?: %orig;
}

- (BOOL)unsafePeekBoolForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.boolValue : %orig;
}

- (NSInteger)unsafePeekIntegerForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.integerValue : %orig;
}

- (double)doubleForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.doubleValue : %orig;
}

- (double)unsafePeekDoubleForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.doubleValue : %orig;
}

// Some reads, like the default captions setup, only consult the value when the
// switch reports a non-default one.
- (BOOL)hasNonDefaultValueForKey:(NSString*)key {
    return FeatureSwitchOverrideValueForKey(key) ? YES : %orig;
}

%end

%hook TFSInstrumentedFeatureSwitches

- (BOOL)boolForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.boolValue : %orig;
}

- (NSInteger)integerForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.integerValue : %orig;
}

- (NSNumber*)numberForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ?: %orig;
}

- (id)rawValueForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ?: %orig;
}

- (BOOL)unsafePeekBoolForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.boolValue : %orig;
}

- (NSInteger)unsafePeekIntegerForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.integerValue : %orig;
}

- (double)doubleForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.doubleValue : %orig;
}

- (double)unsafePeekDoubleForKey:(NSString*)key {
    NSNumber* override = FeatureSwitchOverrideValueForKey(key);
    return override ? override.doubleValue : %orig;
}

- (BOOL)hasNonDefaultValueForKey:(NSString*)key {
    return FeatureSwitchOverrideValueForKey(key) ? YES : %orig;
}

%end

// Chat's switches come from this store, which never asks TFSFeatureSwitches. Only
// the keys named here get the answers above.
static BOOL pfbChatStoreKey(NSString* key) {
    static NSSet<NSString*>* keys;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
      keys = [NSSet setWithArray:@[
          @"xchat_cold_inbox_suggestions_count", @"xchat_voice_messages_transcription_enabled",
          @"xchat_liquid_glass_convo_header_enabled", @"xchat_ask_grok_enabled"
      ]];
    });
    return [keys containsObject:key];
}

%hook _TtC16XFeatureSwitches18FeatureSwitchStore

- (BOOL)boolForKey:(NSString*)key {
    NSNumber* override = pfbChatStoreKey(key) ? FeatureSwitchOverrideValueForKey(key) : nil;
    return override ? override.boolValue : %orig;
}

- (NSInteger)integerForKey:(NSString*)key defaultValue:(NSInteger)fallback {
    NSNumber* override = pfbChatStoreKey(key) ? FeatureSwitchOverrideValueForKey(key) : nil;
    return override ? override.integerValue : %orig;
}

%end

// MARK: - Typed feature switch accessors

@interface TFSAccountFeatureSwitches : NSObject
- (BOOL)isAutoplayBackgroundAudioSuppressionEnabled;
@end

%hook TFSAccountFeatureSwitches

// Sets the scroll indicator in -[TFNDataViewController loadView]; the read
// bypasses the boolForKey: funnels above via a Swift access-once provider.
+ (BOOL)isShowsVerticalScrollIndicatorEnabled {
    if ([PFBSettings boolForKey:@"show_scroll_indicator"]) {
        PFBCOMPAT_ACTION(PFBCompat_show_scroll_indicator, @"scroll bar shown");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_show_scroll_indicator, @"read by Twitter");
    return %orig;
}

// Twitter's switch for interrupting other apps' audio when a muted timeline video
// starts to play.
- (BOOL)isAutoplayBackgroundAudioSuppressionEnabled {
    BOOL suppress = %orig;
    if (![PFBSettings boolForKey:@"keep_background_audio"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_keep_background_audio, @"read by Twitter");
        return suppress;
    }
    if (suppress) {
        PFBCOMPAT_ACTION(PFBCompat_keep_background_audio, @"background audio kept");
    } else {
        PFBCOMPAT_OBSERVE(PFBCompat_keep_background_audio, @"already off in Twitter");
    }
    return NO;
}

// Premium row in Settings. Its own gate is on for everyone as an upsell, so %orig
// cannot hide it: the answer is short-circuited to NO unless the provider reports a
// genuinely premium account.
- (BOOL)isSubscriptionsSettingsItemEnabledWithProvider:(id)provider {
    if (![provider respondsToSelector:@selector(isPremiumTierUser)]) {
        return %orig;
    }

    BOOL saved = ReportGenuineSubscription;
    ReportGenuineSubscription = YES;
    BOOL genuinePremium =
        ((BOOL (*)(id, SEL))objc_msgSend)(provider, @selector(isPremiumTierUser));
    ReportGenuineSubscription = saved;

    if (!genuinePremium) {
        return NO;
    }
    return %orig;
}

// Custom navigation: tab gates read as typed accessors instead of through the
// keyed funnels, forced on like the keyed gates so their panels' entries build.
- (BOOL)birdwatchHomePageIsEnabled {
    if (ReportGenuineTabGates) {
        return %orig;
    }
    return YES;
}

- (BOOL)birdwatchHistoryIsEnabled {
    if (ReportGenuineTabGates) {
        return %orig;
    }
    return YES;
}

%end

// MARK: - Override the login screens

%hook T1AccountsViewController

- (void)private_startLoginFlow {
    [PFBWebLoginViewController presentFrom:(UIViewController*)self];
    PFBCOMPAT_ACTION(PFBCompat_web_login, @"web login shown to add an account");
}

%end

%hook T1HostViewController

- (void)makeOnboardingViewControllerWithCompletion:(void (^)(id))completion {
    if (completion == nil) {
        %orig;
        return;
    }
    completion([PFBWebLoginViewController rootNavigationController]);
    PFBCOMPAT_ACTION(PFBCompat_web_login, @"web login shown signed out");
}

%end

// MARK: - Full-resolution media, photo half

// Whether auto_highest_load is on. The Compatibility sheet counts an action when it
// is, and notes the read when it is not.
static BOOL pfbForcesHighestQuality(void) {
    if ([PFBSettings boolForKey:@"auto_highest_load"]) {
        PFBCOMPAT_ACTION(PFBCompat_auto_highest_load, @"best quality image");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_auto_highest_load, @"read by Twitter");
    return NO;
}

%hook T1ImageDisplayView

- (BOOL)_tfn_shouldUseHighestQualityImage {
    if (pfbForcesHighestQuality()) {
        return YES;
    }
    return %orig;
}

- (BOOL)_tfn_shouldUseHighQualityImage {
    if (pfbForcesHighestQuality()) {
        return YES;
    }
    return %orig;
}

%end

// MARK: - Promoted content

// Whether hide_promoted is on. The Compatibility sheet counts an action when it is,
// and notes the read when it is not.
static BOOL pfbHidesPromoted(void) {
    if ([PFBSettings boolForKey:@"hide_promoted"]) {
        PFBCOMPAT_ACTION(PFBCompat_hide_promoted, @"ad slot off");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_hide_promoted, @"read by Twitter");
    return NO;
}

// API commands copy this off their context when building requests.
%hook TFNTwitterAPICommandContext

- (BOOL)allowPromotedContent {
    if (pfbHidesPromoted()) {
        return NO;
    }
    return %orig;
}

%end

// MARK: - Account feature gates

// Whether disable_sensitive_tweet_warnings is on. The Compatibility sheet counts an
// action when it is, and notes the read when it is not.
static BOOL pfbSkipsSensitiveWarnings(void) {
    if ([PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"]) {
        PFBCOMPAT_ACTION(PFBCompat_disable_sensitive_tweet_warnings, @"warning skipped");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_disable_sensitive_tweet_warnings, @"read by Twitter");
    return NO;
}

%hook TFNTwitterAccount

// Every account-level premium check funnels through -isSubscribedTo:
// (isPremiumTierUser checks tiers 0/7/8, isVerifiedPremiumTierUser 0/8), so
// forcing those tiers here unlocks premium from one stable seam.
- (BOOL)isSubscribedTo:(NSUInteger)tier {
    if (!ReportGenuineSubscription && (tier == 0 || tier == 7 || tier == 8)) {
        PFBCOMPAT_ACTION(PFBCompat_premium_unlock, @"premium tier granted");
        return YES;
    }
    return %orig;
}

// Analytics shown on the Menu page: Twitter shows it only to an account that is not Premium,
// so its own check, and no other, finds the account not Premium.
- (BOOL)isPremiumTierUser {
    if ([PFBSidebarItems isAnalyticsPremiumCheck:__builtin_return_address(0)]) {
        return NO;
    }
    return %orig;
}

- (BOOL)isSensitiveTweetWarningsComposeEnabled {
    if (pfbSkipsSensitiveWarnings()) {
        return NO;
    }
    return %orig;
}

- (BOOL)isSensitiveTweetWarningsConsumeEnabled {
    if (pfbSkipsSensitiveWarnings()) {
        return NO;
    }
    return %orig;
}

- (BOOL)isAgeAssuranceAgeVerificationFlowEnabled {
    if ([PFBSettings boolForKey:@"bypass_age_verification"]) {
        PFBCOMPAT_ACTION(PFBCompat_bypass_age_verification, @"age check skipped");
        return NO;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_bypass_age_verification, @"read by Twitter");
    return %orig;
}

- (BOOL)isVideoDynamicAdEnabled {
    if (pfbHidesPromoted()) {
        return NO;
    }
    return %orig;
}

// Custom navigation: the Money tab's gate, granted per account/region by the
// server, forced on like the switch-keyed tab gates so the panel's entry
// builds.
- (BOOL)canAccessXPayments {
    if (ReportGenuineTabGates) {
        return %orig;
    }
    return YES;
}

%end

// The profile's Pay button asks for the viewer's Money access: it gets the real answer,
// so the gate forced above only offers the Money tab.
%hook T1ProfileUserViewModel

- (BOOL)hasAccessToPayments {
    BOOL saved = ReportGenuineTabGates;
    ReportGenuineTabGates = YES;
    BOOL access = %orig;
    ReportGenuineTabGates = saved;
    if (!access) {
        PFBCOMPAT_ACTION(PFBCompat_custom_tab_bar, @"profile Pay button follows the real Money access");
    }
    return access;
}

%end

// MARK: - Genuine subscription status

// A few paths report subscription status outward (to marketing) or expose real
// subscription management; run them against the genuine status so a forced
// unlock is never announced as premium.

%hook T1AppServicesManager

// Sets the account's tier as a Braze attribute on every activation.
- (id)_brazeTierStringForAccount:(id)account {
    BOOL saved = ReportGenuineSubscription;
    ReportGenuineSubscription = YES;
    id result = %orig;
    ReportGenuineSubscription = saved;
    return result;
}

%end

%hook T1TabbedAppNavigation

// Opens the real subscription management flow; its premium check should see the
// genuine status so a forced unlock stops here.
- (void)showPremiumHubManageSubscriptionWithSource:(NSInteger)source
                                    withCompletion:(id)completion {
    BOOL saved = ReportGenuineSubscription;
    ReportGenuineSubscription = YES;
    %orig;
    ReportGenuineSubscription = saved;
}

%end

%hook T1ProfileSummaryView

// The "under review" prompt shows for a verified-premium user not yet
// blue-verified — a state the forced tier fabricates for a non-subscriber, so
// read it against the genuine status.
- (BOOL)shouldShowUnderReviewButton {
    BOOL saved = ReportGenuineSubscription;
    ReportGenuineSubscription = YES;
    BOOL result = %orig;
    ReportGenuineSubscription = saved;
    return result;
}

%end

// MARK: - Custom navigation - genuine panel availability

// Whether a panel would be tab-eligible without the forced gates: the tab bar
// editor only offers genuine panels, and the dash spoof keeps the rest out of
// the drawer.

static id accountFeatureSwitches(void) {
    Class switchesClass = objc_getClass("TFSAccountFeatureSwitches");
    if (![(id)switchesClass
            respondsToSelector:@selector(lastUsedAccountFeatureSwitches)]) {
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)(
        (id)switchesClass, @selector(lastUsedAccountFeatureSwitches));
}

static BOOL genuineTabGateFlag(id receiver, SEL selector) {
    if (![receiver respondsToSelector:selector]) {
        return NO;
    }

    BOOL saved = ReportGenuineTabGates;
    ReportGenuineTabGates = YES;
    BOOL value = ((BOOL (*)(id, SEL))objc_msgSend)(receiver, selector);
    ReportGenuineTabGates = saved;
    return value;
}

static id featureSwitchesProvider(void) {
    id accountSwitches = accountFeatureSwitches();
    if (![accountSwitches respondsToSelector:@selector(provider)]) {
        return nil;
    }
    return ((id (*)(id, SEL))objc_msgSend)(accountSwitches, @selector(provider));
}

static BOOL genuineSwitchBool(NSString* key) {
    id provider = featureSwitchesProvider();
    if (![provider respondsToSelector:@selector(boolForKey:)]) {
        return NO;
    }

    BOOL saved = ReportGenuineTabGates;
    ReportGenuineTabGates = YES;
    BOOL value = ((BOOL (*)(id, SEL, NSString*))objc_msgSend)(
        provider, @selector(boolForKey:), key);
    ReportGenuineTabGates = saved;
    return value;
}

BOOL PFBPanelIsGenuinelyAvailable(long long panelID) {
    switch (panelID) {
        case 13: { // Community Notes
            id switches = accountFeatureSwitches();
            return genuineTabGateFlag(switches,
                                      @selector(birdwatchHomePageIsEnabled)) &&
                   genuineTabGateFlag(switches, @selector(birdwatchHistoryIsEnabled));
        }
        case 15: // Premium hub
            return genuineSwitchBool(@"subscriptions_premium_hub_enabled");
        case 16: // Jobs
            return genuineSwitchBool(@"recruiting_global_jobs_hub_enabled") ||
                   genuineSwitchBool(@"recruiting_jetfuel_jobs_hub_enabled");
        case 17: { // Money
            id hostClass = (id)objc_getClass("T1HostViewController");
            if (![hostClass respondsToSelector:@selector(sharedHostViewController)]) {
                return NO;
            }
            id host = ((id (*)(id, SEL))objc_msgSend)(hostClass, @selector(sharedHostViewController));
            if (![host respondsToSelector:@selector(currentAccount)]) {
                return NO;
            }
            id account =
                ((id (*)(id, SEL))objc_msgSend)(host, @selector(currentAccount));
            return genuineTabGateFlag(account, @selector(canAccessXPayments));
        }
        default: // Panels the app builds, or the unlock enables, for everyone
            return YES;
    }
}

// MARK: - Custom navigation - side drawer rows

// The drawer builds a row for each panel absent from the tab bar, from a snapshot
// taken in updateVisiblePanelIDs. Extra panels are injected only there, scoped by a
// flag, so other readers see the real tab state.

static __thread BOOL DashPanelIDQuery = NO;

// While the presenter reports the menu open, the glass navigation's list is answered too:
// Twitter also rebuilds the open menu from its Swift side.
static BOOL gPFBDashMenuOpen;

static void PFBDashRebuild(id controller) {
    SEL update = NSSelectorFromString(@"updateVisiblePanelIDs");
    if ([controller respondsToSelector:update]) {
        ((void (*)(id, SEL))objc_msgSend)(controller, update);
    }
}

void PFBDashRefresh(void) {
    Class splitClass = NSClassFromString(@"T1AppSplitViewController");
    SEL content = NSSelectorFromString(@"dashContentController");
    for (UIScene* scene in UIApplication.sharedApplication.connectedScenes) {
        if (![scene isKindOfClass:[UIWindowScene class]]) {
            continue;
        }
        for (UIWindow* window in ((UIWindowScene*)scene).windows) {
            NSMutableArray<UIViewController*>* queue = [NSMutableArray array];
            if (window.rootViewController) {
                [queue addObject:window.rootViewController];
            }
            for (NSUInteger index = 0; index < queue.count && index < 200; index++) {
                UIViewController* controller = queue[index];
                if (splitClass && [controller isKindOfClass:splitClass] && [controller respondsToSelector:content]) {
                    PFBDashRebuild(((id (*)(id, SEL))objc_msgSend)(controller, content));
                    return;
                }
                [queue addObjectsFromArray:controller.childViewControllers];
            }
        }
    }
}

%hook T1DashContentController

- (void)updateVisiblePanelIDs {
    // A nested update would clear the flag for the rest of the outer one.
    BOOL outer = !DashPanelIDQuery;
    if (!outer) {
        PFBCompatMeasure(@"side menu panels", @"panel list updated inside its own update", 2);
    } else {
        [PFBSidebarItems beginBuildOfContent:self];
    }
    DashPanelIDQuery = YES;
    %orig;
    DashPanelIDQuery = NO;
    if (outer) {
        [PFBSidebarItems endBuildOfContent:self];
    }
}

// Each close resets the content to Twitter's full list, and some ways of opening show it
// without a rebuild: rebuilt at once, it keeps the trimmed list.
- (void)prepareForReuse {
    %orig;
    PFBDashRebuild(self);
}

%end

@interface T1AppSplitViewController : UIViewController
- (void)private_loadDashHostView;
@end

// Until a first rebuild the content holds Twitter's full list: it is built as its host loads.
%hook T1AppSplitViewController

- (void)private_loadDashHostView {
    %orig;
    SEL content = NSSelectorFromString(@"dashContentController");
    if ([(id)self respondsToSelector:content]) {
        PFBDashRebuild(((id (*)(id, SEL))objc_msgSend)(self, content));
    }
}

%end

// Whether a panel list read now gets PrimeFreeBird's answer for the side menu, from the glass
// navigation or from the classic one.
static BOOL PFBDashAnswerApplies(BOOL glassNavigation) {
    return DashPanelIDQuery || (glassNavigation && gPFBDashMenuOpen);
}

@interface T1DashContentPresenter : NSObject
- (void)dashDidSettleOpen:(BOOL)open;
@end

%hook T1DashContentPresenter

- (void)dashDidSettleOpen:(BOOL)open {
    gPFBDashMenuOpen = open;
    %orig;
}

%end

// The sidebar's rebuild names each of some items once it keeps it: the Menu page offers
// those, and an item hidden from it must not be named.
%hook T1PanelIdentity

+ (NSString*)localizedNameForPanelID:(long long)panelID {
    if (DashPanelIDQuery) {
        [PFBSidebarItems noteBuiltPanel:(NSInteger)panelID];
    }
    return %orig;
}

%end

// The tab bar's panels as the drawer reads them, with Grok's shortcut and the items hidden
// from the Menu page.
static NSArray* PFBDashPanelIDs(NSArray* panelIDs) {
    if (![panelIDs isKindOfClass:[NSArray class]]) {
        return panelIDs;
    }
    [PFBSidebarItems recordTabPanelIDs:panelIDs];
    NSMutableArray* spoofed = [panelIDs mutableCopy];
    void (^claim)(NSNumber*) = ^(NSNumber* panelID) {
        if (![spoofed containsObject:panelID]) {
            [spoofed addObject:panelID];
        }
    };

    if ([PFBSettings boolForKey:@"hide_grok_sidebar"]) {
        PFBCOMPAT_ACTION(PFBCompat_hide_grok_sidebar, @"Grok panel hidden");
        claim(@14);
    } else {
        PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_sidebar, @"Grok panel found");
    }

    NSArray<NSNumber*>* hidden = [PFBSidebarItems hiddenPanelIDs];
    if (hidden.count) {
        PFBCOMPAT_ACTION(PFBCompat_customize_sidebar, @"sidebar items hidden");
        for (NSNumber* panelID in hidden) {
            claim(panelID);
        }
    } else {
        PFBCOMPAT_OBSERVE(PFBCompat_customize_sidebar, @"sidebar list read");
    }
    return spoofed;
}

%hook T1TabbedAppNavigationViewController

- (NSArray*)visiblePanelIDsForAppNavigation:(id)appNavigation {
    NSArray* panelIDs = %orig;
    return PFBDashAnswerApplies(NO) ? PFBDashPanelIDs(panelIDs) : panelIDs;
}

%end

@interface _TtC14T1TwitterSwift20XTabbedAppNavigation : NSObject
- (NSArray*)visiblePanelIDs;
@end

// Twitter's native glass navigation answers the drawer itself. Its list also gives the
// tab editor Twitter's panels; the glass bar is built from Twitter's own tab
// settings, not from this list.
%hook _TtC14T1TwitterSwift20XTabbedAppNavigation

- (NSArray*)visiblePanelIDs {
    NSArray* panelIDs = %orig;
    if (PFBDashAnswerApplies(YES)) {
        return PFBDashPanelIDs(panelIDs);
    }
    [PFBCustomTabBarUtility recordPanelIDs:panelIDs];
    return panelIDs;
}

%end

// MARK: - Grok creation - photo editor

// The photo editor's Edit with Grok entry has no feature switch of its own;
// both delegates hardcode YES.

// Whether hide_grok_create is on. The Compatibility sheet counts an action when it
// is, and notes the read when it is not.
static BOOL pfbHidesGrokCreate(void) {
    if ([PFBSettings boolForKey:@"hide_grok_create"]) {
        PFBCOMPAT_ACTION(PFBCompat_hide_grok_create, @"Grok creation tool off");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_hide_grok_create, @"read by Twitter");
    return NO;
}

%hook T1TweetComposeViewController

- (BOOL)photoEditorCanEditWithGrok:(id)photoEditor {
    if (pfbHidesGrokCreate()) {
        return NO;
    }
    return %orig;
}

%end

%hook T1StatusPhotoEditorHandler

- (BOOL)photoEditorCanEditWithGrok:(id)photoEditor {
    if (pfbHidesGrokCreate()) {
        return NO;
    }
    return %orig;
}

%end

// MARK: - Grok creation - buttons without a switch

// The Imagine button under posts, the create-your-own button and the immersive
// player's create-your-own pill read no switch: their own visibility is turned down.
%hook T1StandardStatusDownloadGrokImagineButtonViewAdapter

- (BOOL)shouldBeVisibleForViewModel:(id)viewModel {
    PFBCompatReach(PFBCompatPath_grok_imagine_button);
    if (pfbHidesGrokCreate()) {
        return NO;
    }
    return %orig;
}

%end

%hook T1StandardStatusGrokCreateOwnButtonAdapter

- (BOOL)shouldBeVisibleForViewModel:(id)viewModel {
    PFBCompatReach(PFBCompatPath_grok_create_own_button);
    if (pfbHidesGrokCreate()) {
        return NO;
    }
    return %orig;
}

%end

static const char* kPFBGrokPillHiddenKey = "pfbGrokPillHidden";

%hook _TtC14T1TwitterSwift36ImmersiveShimmerPillButtonPluginView

// Shown again only when the tweak hid it, so a pill Twitter hides itself stays hidden.
- (void)layoutSubviews {
    %orig;
    PFBCompatReach(PFBCompatPath_grok_create_own_pill);
    UIView* pill = (UIView*)self;
    if (pfbHidesGrokCreate()) {
        if (!pill.hidden) {
            objc_setAssociatedObject(pill, kPFBGrokPillHiddenKey, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
            pill.hidden = YES;
        }
    } else if (objc_getAssociatedObject(pill, kPFBGrokPillHiddenKey)) {
        objc_setAssociatedObject(pill, kPFBGrokPillHiddenKey, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        pill.hidden = NO;
    }
}

%end

// MARK: - Sensitive media warnings

// Twitter's sensitive box over a whole Tweet: for a possibly sensitive Tweet with media, Twitter
// answers yes without the account gate above, which only covers a warning the author added.
static BOOL pfbShowsSensitiveTweet(BOOL sensitive) {
    PFBCompatReach(PFBCompatPath_sensitive_box);
    return sensitive && pfbSkipsSensitiveWarnings();
}

%hook TFNTwitterStatus

- (BOOL)hasImageInterstitial {
    if (pfbSkipsSensitiveWarnings()) {
        return NO;
    }
    return %orig;
}

- (id)imageInterstitial {
    if (pfbSkipsSensitiveWarnings()) {
        return nil;
    }
    return %orig;
}

- (id)innerImageInterstitial {
    if (pfbSkipsSensitiveWarnings()) {
        return nil;
    }
    return %orig;
}

- (BOOL)isPossiblySensitiveViewModelForAccount:(id)account {
    BOOL sensitive = %orig;
    return pfbShowsSensitiveTweet(sensitive) ? NO : sensitive;
}

%end

%hook URTTimelineStatusItemViewModel

- (BOOL)isPossiblySensitiveViewModelForAccount:(id)account {
    BOOL sensitive = %orig;
    return pfbShowsSensitiveTweet(sensitive) ? NO : sensitive;
}

%end

// Twitter's own "show sensitive media" setting, which also decides the warning screen of a
// sensitive account. With the option on, it reads as on.
%hook TFSTwitterSettings

- (BOOL)showSensitiveMedia {
    BOOL shown = %orig;
    PFBCompatReach(PFBCompatPath_sensitive_setting);
    if (![PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_disable_sensitive_tweet_warnings, @"Twitter's setting read: %@", shown ? @"on" : @"off");
        return shown;
    }
    if (shown) {
        PFBCOMPAT_OBSERVE(PFBCompat_disable_sensitive_tweet_warnings, @"Twitter's setting already on");
        return YES;
    }
    PFBCOMPAT_ACTION(PFBCompat_disable_sensitive_tweet_warnings, @"Twitter's setting turned on");
    return YES;
}

%end

// Twitter's box still due with the option on: the report gets it once, with its view model.
%hook T1StandardStatusSensitiveContentViewAdapter

- (BOOL)shouldBeVisibleForViewModel:(id)model {
    BOOL visible = %orig;
    static BOOL noted;
    if (!visible || noted || ![PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"]) {
        return visible;
    }
    noted = YES;
    PFBCompatMeasure(@"warnings", [NSString stringWithFormat:@"sensitive box still due, for %@",
                                                            model ? NSStringFromClass([model class]) : @"no model"],
                     3);
    return visible;
}

%end

%hook HFHealthSafetyFeature

+ (BOOL)isTweetMedialInterstitialEnabled:(id)featureSwitches {
    if (pfbSkipsSensitiveWarnings()) {
        return NO;
    }
    return %orig;
}

%end

// Twitter's blur over one sensitive photo or video, with its Show button. With the option on,
// the button is pressed once Twitter has set the view up, unless Twitter asks for an age check,
// and the Hide button left on the media is put away.
static char kPFBBlurRevealPending;
static char kPFBBlurButtonHidden;

// A yes-or-no answer, asked only of an object that answers with one.
static BOOL pfbAskBool(id object, SEL selector, id argument, BOOL* answered) {
    NSMethodSignature* signature = [object respondsToSelector:selector] ? [object methodSignatureForSelector:selector] : nil;
    char type = signature ? signature.methodReturnType[0] : 0;
    *answered = type == 'B' || type == 'c';
    if (!*answered) {
        return NO;
    }
    return signature.numberOfArguments > 2 ? ((BOOL (*)(id, SEL, id))objc_msgSend)(object, selector, argument)
                                           : ((BOOL (*)(id, SEL))objc_msgSend)(object, selector);
}

static UIButton* pfbBlurButton(UIView* blur) {
    Ivar ivar = class_getInstanceVariable(object_getClass(blur), "$__lazy_storage_$_showOrHideMediaButton");
    id button = ivar ? object_getIvar(blur, ivar) : nil;
    return [button isKindOfClass:[UIButton class]] && [button isDescendantOfView:blur] ? button : nil;
}

static void pfbUpdateBlurButton(UIView* blur) {
    UIButton* button = pfbBlurButton(blur);
    if (!button) {
        return;
    }
    BOOL answered = NO;
    BOOL shown = pfbAskBool(blur, @selector(blurViewIsHidden), nil, &answered);
    BOOL hide = answered && shown && [PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"];
    if (hide && !button.hidden) {
        objc_setAssociatedObject(button, &kPFBBlurButtonHidden, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        button.hidden = YES;
    } else if (!hide && objc_getAssociatedObject(button, &kPFBBlurButtonHidden)) {
        objc_setAssociatedObject(button, &kPFBBlurButtonHidden, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
        button.hidden = NO;
    }
}

static void pfbRevealBlurredMedia(UIView* blur) {
    BOOL answered = NO;
    BOOL shown = pfbAskBool(blur, @selector(blurViewIsHidden), nil, &answered);
    if (!blur.window || blur.hidden || !answered || shown) {
        return;
    }
    if (![PFBSettings boolForKey:@"disable_sensitive_tweet_warnings"]) {
        PFBCOMPAT_OBSERVE(PFBCompat_disable_sensitive_tweet_warnings, @"blurred media seen");
        return;
    }
    SEL getter = @selector(delegate);
    id delegate = [blur respondsToSelector:getter] && [blur methodSignatureForSelector:getter].methodReturnType[0] == '@'
                      ? ((id (*)(id, SEL))objc_msgSend)(blur, getter)
                      : nil;
    BOOL ageCheck = pfbAskBool(delegate, @selector(blurViewRequiresAgeVerificationToRevealWithBlurView:), blur, &answered);
    if (!answered || ageCheck) {
        PFBCompatMeasure(@"warnings", answered ? @"blurred media kept: Twitter asks for an age check"
                                               : @"blurred media kept: age check not readable", 2);
        return;
    }
    UIButton* button = pfbBlurButton(blur);
    SEL press = @selector(showOrHideMediaButtonPressed:);
    if (!button || ![blur respondsToSelector:press]) {
        PFBCompatMeasure(@"warnings", @"blurred media kept: Show button not found", 2);
        return;
    }
    ((void (*)(id, SEL, id))objc_msgSend)(blur, press, button);
    PFBCOMPAT_ACTION(PFBCompat_disable_sensitive_tweet_warnings, @"blurred media shown");
    pfbUpdateBlurButton(blur);
}

// Twitter sets the view and its delegate up after it reaches the window: the reveal waits a turn.
static void pfbScheduleBlurReveal(UIView* blur) {
    if (!blur.window || objc_getAssociatedObject(blur, &kPFBBlurRevealPending)) {
        return;
    }
    objc_setAssociatedObject(blur, &kPFBBlurRevealPending, @YES, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
    __weak UIView* weakBlur = blur;
    dispatch_async(dispatch_get_main_queue(), ^{
      UIView* view = weakBlur;
      if (view) {
          objc_setAssociatedObject(view, &kPFBBlurRevealPending, nil, OBJC_ASSOCIATION_RETAIN_NONATOMIC);
          pfbRevealBlurredMedia(view);
      }
    });
}

%hook HFSensitiveTweetBlurredInterstitialView

- (void)didMoveToWindow {
    %orig;
    pfbUpdateBlurButton((UIView*)self);
    pfbScheduleBlurReveal((UIView*)self);
}

- (void)layoutSubviews {
    %orig;
    pfbUpdateBlurButton((UIView*)self);
}

- (void)setBlurViewIsHidden:(BOOL)hidden {
    %orig;
    pfbUpdateBlurButton((UIView*)self);
    if (!hidden) {
        pfbScheduleBlurReveal((UIView*)self);
    }
}

%end

// MARK: - Full HD video uploads

// Full-HD uploads are gated by three getters on two classes; answering yes to all
// three lets the composer send 1080p instead of the compressed default.

// Whether upload_full_hd_videos is on. The Compatibility sheet counts an action when
// it is, and notes the read when it is not.
static BOOL pfbAllowsFullHDUpload(void) {
    if ([PFBSettings boolForKey:@"upload_full_hd_videos"]) {
        PFBCOMPAT_ACTION(PFBCompat_upload_full_hd_videos, @"Full HD upload allowed");
        return YES;
    }
    PFBCOMPAT_OBSERVE(PFBCompat_upload_full_hd_videos, @"read by Twitter");
    return NO;
}

%hook T1VideoQualityUploadSettings

- (BOOL)shouldAllowFullHdVideoUpload:(long long)upload {
    if (pfbAllowsFullHDUpload()) {
        return YES;
    }
    return %orig;
}

%end

%hook T1LongerVideoUploadEnabledConfig

- (BOOL)isUploadFullHDVideoEnabled {
    if (pfbAllowsFullHDUpload()) {
        return YES;
    }
    return %orig;
}

- (BOOL)isUploadFullHDVideoEnabledByDefault {
    if (pfbAllowsFullHDUpload()) {
        return YES;
    }
    return %orig;
}

%end
