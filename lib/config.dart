/// Global application constants.
const String kAppName = String.fromEnvironment(
  'APP_NAME',
  defaultValue: 'Music Player',
);

/// Notification channel configuration for background audio playback.
const String kAudioNotificationChannelId = 'com.personal.spotify_app.channel.audio';
const String kAudioNotificationChannelName = kAppName;
