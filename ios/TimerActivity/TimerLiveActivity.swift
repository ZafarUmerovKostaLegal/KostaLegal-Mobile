import ActivityKit
import AppIntents
import SwiftUI
import WidgetKit

@main
struct TimerActivityBundle: WidgetBundle {
  var body: some Widget {
    TimerLiveActivity()
  }
}

struct TimerLiveActivity: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: TimerActivityAttributes.self) { context in
      TimerLockScreenView(timerId: context.attributes.timerId, state: context.state)
        .padding(16)
        .activityBackgroundTint(Color(red: 0.07, green: 0.08, blue: 0.11))
        .activitySystemActionForegroundColor(.white)
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          TimerStatusLabel(paused: context.state.paused)
            .padding(.leading, 4)
        }
        DynamicIslandExpandedRegion(.trailing) {
          TimerElapsedText(state: context.state)
            .font(.title2.weight(.semibold))
            .frame(maxWidth: 110, alignment: .trailing)
            .padding(.trailing, 4)
        }
        DynamicIslandExpandedRegion(.bottom) {
          TimerControlsRow(timerId: context.attributes.timerId, state: context.state)
            .padding(.horizontal, 4)
        }
      } compactLeading: {
        TimerStatusIcon(paused: context.state.paused)
      } compactTrailing: {
        TimerElapsedText(state: context.state)
          .font(.caption.weight(.semibold))
          .frame(maxWidth: 56, alignment: .trailing)
      } minimal: {
        TimerStatusIcon(paused: context.state.paused)
      }
      .keylineTint(.orange)
    }
  }
}

struct TimerLockScreenView: View {
  let timerId: String
  let state: TimerActivityAttributes.ContentState

  var body: some View {
    VStack(spacing: 10) {
      HStack(spacing: 12) {
        TimerStatusLabel(paused: state.paused)
        Spacer(minLength: 0)
        TimerElapsedText(state: state)
          .font(.title.weight(.semibold))
          .frame(maxWidth: 150, alignment: .trailing)
      }
      TimerControlsRow(timerId: timerId, state: state)
    }
    .foregroundStyle(.white)
  }
}

struct TimerControlsRow: View {
  let timerId: String
  let state: TimerActivityAttributes.ContentState

  var body: some View {
    HStack(spacing: 10) {
      TimerTitleView(state: state)
      Spacer(minLength: 0)
      TimerPauseButton(timerId: timerId, paused: state.paused)
      TimerStopButton(timerId: timerId)
    }
  }
}

struct TimerStatusIcon: View {
  let paused: Bool

  var body: some View {
    Image(systemName: paused ? "pause.circle.fill" : "timer")
      .foregroundStyle(.orange)
  }
}

struct TimerStatusLabel: View {
  let paused: Bool

  var body: some View {
    HStack(spacing: 6) {
      TimerStatusIcon(paused: paused)
      Text(paused ? "Пауза" : "Учёт времени")
        .foregroundStyle(.white.opacity(0.7))
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }
    .font(.caption.weight(.semibold))
  }
}

struct TimerTitleView: View {
  let state: TimerActivityAttributes.ContentState

  var body: some View {
    VStack(alignment: .leading, spacing: 2) {
      Text(state.title)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(.white)
      if !state.subtitle.isEmpty {
        Text(state.subtitle)
          .font(.caption)
          .foregroundStyle(.white.opacity(0.6))
      }
    }
    .lineLimit(1)
  }
}

struct TimerElapsedText: View {
  let state: TimerActivityAttributes.ContentState

  var body: some View {
    label
      .monospacedDigit()
      .multilineTextAlignment(.trailing)
      .lineLimit(1)
      .minimumScaleFactor(0.6)
      .foregroundStyle(.white)
  }

  private var label: Text {
    state.paused ? Text(pausedText) : Text(state.startedAt, style: .timer)
  }

  private var pausedText: String {
    let total = max(0, state.elapsedSeconds)
    let hours = total / 3600
    let minutes = total / 60 % 60
    let seconds = total % 60
    return hours > 0
      ? String(format: "%d:%02d:%02d", hours, minutes, seconds)
      : String(format: "%d:%02d", minutes, seconds)
  }
}

struct TimerStopButton: View {
  let timerId: String

  var body: some View {
    if let url = TimerActivityLink.stop(timerId: timerId) {
      Link(destination: url) {
        Image(systemName: "stop.fill")
          .font(.body.weight(.bold))
          .foregroundStyle(.white)
          .frame(width: 40, height: 40)
          .background(Circle().fill(.red))
      }
      .accessibilityLabel("Остановить")
    }
  }
}

struct TimerPauseButton: View {
  let timerId: String
  let paused: Bool

  var body: some View {
    if #available(iOS 17.0, *) {
      Button(intent: TimerPauseIntent(timerId: timerId, pause: !paused)) {
        Image(systemName: paused ? "play.fill" : "pause.fill")
          .font(.body.weight(.bold))
          .foregroundStyle(.white)
          .frame(width: 40, height: 40)
          .background(Circle().fill(.orange))
      }
      .buttonStyle(.plain)
      .accessibilityLabel(paused ? "Продолжить" : "Пауза")
    }
  }
}
