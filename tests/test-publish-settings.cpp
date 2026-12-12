#include <limits>

#include <gtest/gtest.h>

#include "vdoninja-common.h"
#include "vdoninja-publish-settings.h"
#include "vdoninja-rtp-pacer.h"

using namespace vdoninja;

TEST(PublishSettingsTest, CompatibilityDefaultsRemainConservative)
{
	const OutputSettings defaults;
	EXPECT_EQ(defaults.videoCodec, VideoCodec::H264);
	EXPECT_EQ(defaults.audioCodec, AudioCodec::Opus);
	EXPECT_EQ(defaults.videoProtectionMode, VideoProtectionMode::Off);
	EXPECT_FALSE(defaults.enableAudioRed);
	EXPECT_FALSE(defaults.enableAdaptiveBitrate);
	EXPECT_FALSE(defaults.preserveSourceColorFormat);
	// Seconds, not frames: at 30 fps this remains a predictive 60-frame GOP.
	EXPECT_EQ(publishKeyframeInterval(0) * 30, 60);
}

TEST(PublishSettingsTest, ExplicitIdWinsAndStreamKeySuppliesMissingFields)
{
	PublishIdentity identity{"sidebar-id"};
	parsePublishStreamKey("key-id|secret|room|salt|wss://example.test", identity);
	EXPECT_EQ(identity.streamId, "sidebar-id");
	EXPECT_EQ(identity.password, "secret");
	EXPECT_EQ(identity.roomId, "room");
}

TEST(PublishSettingsTest, BareStreamKeyIsUsedBeforeGeneratingAnId)
{
	PublishIdentity identity;
	parsePublishStreamKey(" chosen-id ", identity);
	EXPECT_EQ(identity.streamId, "chosen-id");
}

TEST(PublishSettingsTest, DoesNotImportUnrelatedServiceBareKeys)
{
	PublishIdentity identity;
	parsePublishStreamKey("another-service-secret", identity, false);
	EXPECT_TRUE(identity.streamId.empty());
}

TEST(PublishSettingsTest, ViewerAndCompatibilityKeysRoundTripSpecialCharacters)
{
	const PublishIdentity original{"my-screen", "a &+% secret", "my room", "custom salt", "wss://example.test:443"};
	PublishIdentity loaded;
	parsePublishStreamKey(buildPublishUrl(original, true), loaded);
	EXPECT_EQ(loaded.streamId, original.streamId);
	EXPECT_EQ(loaded.password, original.password);
	EXPECT_EQ(loaded.roomId, original.roomId);
	EXPECT_EQ(loaded.salt, original.salt);
	EXPECT_EQ(loaded.wssHost, original.wssHost);
	const auto view = buildPublishUrl(loaded);
	EXPECT_NE(view.find("?view=my-screen"), std::string::npos);
	EXPECT_NE(view.find("&solo"), std::string::npos);
	EXPECT_NE(view.find("&wss2="), std::string::npos);
}

TEST(PublishSettingsTest, SignalingOverrideRetainsNativeBrowserProtocol)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=chosen&password=secret&wss=wss://proxywss.rtc.ninja:443", identity);
	const auto view = buildPublishUrl(identity);
	EXPECT_EQ(view.find("&wss="), std::string::npos);
	EXPECT_NE(view.find("&wss2="), std::string::npos);
	PublishIdentity loaded;
	parsePublishStreamKey(view, loaded);
	EXPECT_EQ(loaded.wssHost, "wss://proxywss.rtc.ninja:443");
	EXPECT_EQ(loaded.password, "secret");
}

TEST(PublishSettingsTest, OmitsBlankAndDefaultSignalingFromViewerAndPushUrls)
{
	for (const char *host : {"", " \t\r\n", DEFAULT_WSS_HOST, "wss://wss.vdo.ninja:443", "wss://wss.vdo.ninja/",
	                         "wss://wss.vdo.ninja:443/", " WSS://WSS.VDO.NINJA:443/ "}) {
		SCOPED_TRACE(host);
		const PublishIdentity identity{"chosen", "secret", "", DEFAULT_SALT, host};
		EXPECT_EQ(buildPublishUrl(identity), "https://vdo.ninja/?view=chosen&password=secret");
		EXPECT_EQ(buildPublishUrl(identity, true), "https://vdo.ninja/?push=chosen&password=secret");
	}
}

TEST(PublishSettingsTest, OmitsDefaultSignalingImportedFromLegacyStreamKey)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=chosen&password=secret&wss=wss://wss.vdo.ninja:443", identity);
	EXPECT_EQ(buildPublishUrl(identity), "https://vdo.ninja/?view=chosen&password=secret");
}

TEST(PublishSettingsTest, PreservesCustomSignalingInViewerAndPushUrls)
{
	for (const char *host : {"wss://proxywss.rtc.ninja:443", "wss://wss.vdo.ninja:4443", "ws://wss.vdo.ninja:443",
	                         "wss://wss.vdo.ninja/CustomPath?token=A&B=2", "wss://signal.example:443/CustomPath"}) {
		SCOPED_TRACE(host);
		for (bool push : {false, true}) {
			const PublishIdentity identity{"chosen", "", "", DEFAULT_SALT, std::string(" ") + host + " "};
			const std::string url = buildPublishUrl(identity, push);
			EXPECT_EQ(url.find("&wss="), std::string::npos);
			ASSERT_NE(url.find("&wss2="), std::string::npos);
			PublishIdentity loaded;
			parsePublishStreamKey(url, loaded);
			EXPECT_EQ(loaded.wssHost, host);
		}
	}
}

TEST(PublishSettingsTest, ViewUrlNeverStripsAnIdThatLooksLikeAHash)
{
	EXPECT_EQ(buildPublishUrl({"my-screen123abc", "false"}), "https://vdo.ninja/?view=my-screen123abc&password=false");
	EXPECT_TRUE(buildPublishUrl({}).empty());
}

TEST(PublishSettingsTest, RoomInviteSelectsReturnWithoutReusingPublisherOrViewerIdentity)
{
	const auto invite = buildRoomGuestInviteUrl({"program", "secret", "group"});
	EXPECT_EQ(invite, "https://vdo.ninja/?room=group&broadcast=program&password=secret");
	EXPECT_EQ(invite.find("push="), std::string::npos);
	EXPECT_EQ(invite.find("view="), std::string::npos);
	EXPECT_EQ(invite.find("solo"), std::string::npos);
	EXPECT_TRUE(buildRoomGuestInviteUrl({"program"}).empty());
	EXPECT_TRUE(buildRoomGuestInviteUrl({"", "", "group"}).empty());
	EXPECT_TRUE(buildRoomGuestInviteUrl({"program", "", " \t"}).empty());
}

TEST(PublishSettingsTest, RoomInvitePreservesEncodedCredentialsAndCustomConnectionIdentity)
{
	const PublishIdentity identity{" program ", "a &+% secret", " my room ", "custom salt",
	                               "wss://signal.test/path?a=1&b=2"};
	const auto invite = buildRoomGuestInviteUrl(identity);
	EXPECT_NE(invite.find("?room=my%20room&broadcast=program"), std::string::npos);
	EXPECT_NE(invite.find("&password=a%20%26%2b%25%20secret"), std::string::npos);
	PublishIdentity parsed;
	parsePublishStreamKey(invite, parsed);
	EXPECT_EQ(parsed.roomId, "my room");
	EXPECT_EQ(parsed.password, identity.password);
	EXPECT_EQ(parsed.salt, identity.salt);
	EXPECT_EQ(parsed.wssHost, identity.wssHost);
	EXPECT_EQ(buildRoomGuestInviteUrl({"program", "false", "group", DEFAULT_SALT, DEFAULT_WSS_HOST}),
	          "https://vdo.ninja/?room=group&broadcast=program&password=false");
}

TEST(PublishSettingsTest, BitratesAboveSixAndTwelveMbpsArePreserved)
{
	EXPECT_EQ(publishPacingBitrate("CBR", 12000, 6000, 4000000), 12000000);
	EXPECT_EQ(publishPacingBitrate("CBR", 25000, 6000, 4000000), 25000000);
	EXPECT_EQ(publishPacingBitrate("VBR", 12000, 24000, 4000000), 24000000);
	EXPECT_EQ(publishPacingBitrate("CBR", std::numeric_limits<int64_t>::max(), 0, 4000000), 4000000);
}

TEST(PublishSettingsTest, QualityModesIgnoreInactiveBitrateFields)
{
	for (const auto *mode : {"ICQ", "LA_ICQ", "CQP", "CRF", "CQ", "VBR_CQ", "icq"}) {
		EXPECT_TRUE(isQualityRateControl(mode));
		const int rate = publishPacingBitrate(mode, 6000, 6000, 4000000);
		EXPECT_EQ(videoPacerBitrateForEncoderRate(rate), 500000000u);
	}
	EXPECT_FALSE(isQualityRateControl("CBR"));
}

TEST(PublishSettingsTest, CompatibilityKeepsShortGopsAndBoundsAutoOrLongGops)
{
	EXPECT_EQ(publishKeyframeInterval(0), 2);
	EXPECT_EQ(publishKeyframeInterval(1), 1);
	EXPECT_EQ(publishKeyframeInterval(2), 2);
	EXPECT_EQ(publishKeyframeInterval(10), 2);
}

TEST(PublishSettingsTest, CustomNvencOptionsCannotRestoreBFrames)
{
	EXPECT_EQ(publishNvencOptions("frameIntervalP=4"), "frameIntervalP=1");
	EXPECT_EQ(publishNvencOptions(" frameIntervalP=3  aqStrength=8 frameIntervalP=5 "),
	          " frameIntervalP=1  aqStrength=8 frameIntervalP=1 ");
	EXPECT_EQ(publishNvencOptions("frameIntervalP=-1 targetQuality=23"), "frameIntervalP=1 targetQuality=23");
	EXPECT_EQ(publishNvencOptions("frameIntervalP=0 frameIntervalP=1"), "frameIntervalP=0 frameIntervalP=1");
	EXPECT_EQ(publishNvencOptions("lookaheadDepth=8 maxBitRate=40000000"), "lookaheadDepth=8 maxBitRate=40000000");
	EXPECT_EQ(publishNvencOptions(""), "");
}

TEST(PublishSettingsTest, AvoidsTuningThatRequiresBFramesWithoutChangingOtherModes)
{
	EXPECT_EQ(publishEncoderTuning("uhq"), "hq");
	EXPECT_EQ(publishEncoderTuning("UHQ"), "hq");
	for (const auto *tuning : {"hq", "ll", "ull", "zerolatency", ""})
		EXPECT_EQ(publishEncoderTuning(tuning), tuning);
}

TEST(PublishSettingsTest, CustomX264OptionsCannotRestoreBFrames)
{
	EXPECT_EQ(publishX264Options("bframes=3"), "bframes=0");
	EXPECT_EQ(publishX264Options(" bframes=3  aq-strength=0.8 bframes=5 "), " bframes=0  aq-strength=0.8 bframes=0 ");
	EXPECT_EQ(publishX264Options("bframes=-1 crf=23"), "bframes=0 crf=23");
	EXPECT_EQ(publishX264Options("bframes=0 bframes=1"), "bframes=0 bframes=0");
	EXPECT_EQ(publishX264Options("bframes=03"), "bframes=0");
}

TEST(PublishSettingsTest, X264CompatibilityPreservesUnrelatedOptionsAndIsIdempotent)
{
	for (const auto *options : {"", "bframes=0", "preset=slow crf=23 rc-lookahead=8", "bframes=", "bframes"})
		EXPECT_EQ(publishX264Options(options), options);
	const auto compatible = publishX264Options(" bframes=3  crf=23 bframes=5 ");
	EXPECT_EQ(publishX264Options(compatible), compatible);
}

TEST(PublishSettingsTest, ImportsFragmentOnlyStreamKeyUrls)
{
	for (const char *prefix : {"https://vdo.ninja/#", "https://vdo.ninja/#?", "https://vdo.ninja/#&"}) {
		PublishIdentity identity;
		parsePublishStreamKey(std::string(prefix) +
		                          "push=cam&password=secret&room=studio&salt=custom&wss2=wss%3A%2F%2Fsignal.example",
		                      identity);
		EXPECT_EQ(identity.streamId, "cam");
		EXPECT_EQ(identity.password, "secret");
		EXPECT_EQ(identity.roomId, "studio");
		EXPECT_EQ(identity.salt, "custom");
		EXPECT_EQ(identity.wssHost, "wss://signal.example");
	}
}

TEST(PublishSettingsTest, ImportsFragmentPasswordWithoutCorruptingQueryStreamId)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=cam#password=secret", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "secret");
	EXPECT_EQ(buildPublishUrl(identity), "https://vdo.ninja/?view=cam&password=secret");
}

TEST(PublishSettingsTest, ImportsFragmentRoomWithoutCorruptingQueryPassword)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=cam&password=secret#room=studio", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "secret");
	EXPECT_EQ(identity.roomId, "studio");
}

TEST(PublishSettingsTest, FragmentValuesOverrideQueryValues)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=query&password=old&room=old&salt=old&wss2=old"
	                      "#push=fragment&password=new&room=new&salt=new&wss2=new",
	                      identity);
	EXPECT_EQ(identity.streamId, "fragment");
	EXPECT_EQ(identity.password, "new");
	EXPECT_EQ(identity.roomId, "new");
	EXPECT_EQ(identity.salt, "new");
	EXPECT_EQ(identity.wssHost, "new");
}

TEST(PublishSettingsTest, LastRepeatedFragmentValueWins)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=query#push=first&push=last&password=first&password=last", identity);
	EXPECT_EQ(identity.streamId, "last");
	EXPECT_EQ(identity.password, "last");
}

TEST(PublishSettingsTest, FragmentEmptyValuesSuppressQueryValues)
{
	for (const char *password : {"password=", "password"}) {
		PublishIdentity identity;
		parsePublishStreamKey(std::string("https://vdo.ninja/?push=cam&password=secret&room=studio#room=&") + password,
		                      identity);
		EXPECT_EQ(identity.streamId, "cam");
		EXPECT_EQ(identity.password, "");
		EXPECT_EQ(identity.roomId, "");
	}
}

TEST(PublishSettingsTest, FragmentSeparatorsDoNotChangeEncodedValues)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/#??view=cam?pw=a%23b%3Fc%26d%2Be+f?room=green%20room", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "a#b?c&d+e f");
	EXPECT_EQ(identity.roomId, "green room");
}

TEST(PublishSettingsTest, NonParameterFragmentDoesNotBecomePartOfPassword)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?push=cam&password=secret#settings", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "secret");
}

TEST(PublishSettingsTest, ExplicitFieldsStillWinOverFragmentValues)
{
	PublishIdentity identity{"explicit", "explicit", "explicit", "explicit", "explicit"};
	parsePublishStreamKey("https://vdo.ninja/#push=fragment&password=new&room=new&salt=new&wss2=new", identity);
	EXPECT_EQ(identity.streamId, "explicit");
	EXPECT_EQ(identity.password, "explicit");
	EXPECT_EQ(identity.roomId, "explicit");
	EXPECT_EQ(identity.salt, "explicit");
	EXPECT_EQ(identity.wssHost, "explicit");
}

TEST(PublishSettingsTest, QueryEncodedHashRemainsLiteralAndViewLinksImport)
{
	PublishIdentity identity;
	parsePublishStreamKey("https://vdo.ninja/?view=cam&password=a%23b#room=studio", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "a#b");
	EXPECT_EQ(identity.roomId, "studio");
}

TEST(PublishSettingsTest, CompactKeysKeepLiteralFragmentCharacters)
{
	PublishIdentity identity;
	parsePublishStreamKey("cam|secret#push=literal|studio|custom|wss://signal.example", identity);
	EXPECT_EQ(identity.streamId, "cam");
	EXPECT_EQ(identity.password, "secret#push=literal");
	EXPECT_EQ(identity.roomId, "studio");
}

TEST(PublishSettingsTest, CompactFieldsCanContainQueryParameters)
{
	PublishIdentity camera;
	parsePublishStreamKey("cam|why?view=other|studio", camera);
	EXPECT_EQ(camera.streamId, "cam");
	EXPECT_EQ(camera.password, "why?view=other");
	EXPECT_EQ(camera.roomId, "studio");

	PublishIdentity relay;
	parsePublishStreamKey("cam|secret|studio|custom|wss://signal.example/path?push=relay", relay);
	EXPECT_EQ(relay.streamId, "cam");
	EXPECT_EQ(relay.password, "secret");
	EXPECT_EQ(relay.roomId, "studio");
	EXPECT_EQ(relay.salt, "custom");
	EXPECT_EQ(relay.wssHost, "wss://signal.example/path?push=relay");
}

TEST(PublishSettingsTest, UrlKeysCanContainLiteralPipesAfterTheQueryStarts)
{
	for (const char *key :
	     {"?view=cam&password=a|b", "vdo.ninja/?push=cam&password=a|b", "https://vdo.ninja/?push=cam&password=a|b"}) {
		SCOPED_TRACE(key);
		PublishIdentity identity;
		parsePublishStreamKey(key, identity);
		EXPECT_EQ(identity.streamId, "cam");
		EXPECT_EQ(identity.password, "a|b");
	}
}
