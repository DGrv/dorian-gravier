# text formatter for the workload per year, as a % of a full (100%) workload.
#
# 100% workload =
#   - 48 h/week  (x 52 weeks = 2496 h/year)
#   - 91 @event days per year
#   - 41 @ka days per year  (key account)
# Total % = average of the three percentages (hours, @event days, @ka days).
# Days per entry come from its duration: more than 4h = 1 day, else 0.5 day.
# Running entries (no end) are skipped. Entries are bucketed by start year.
#
# Adjust the constants below to retune (full-workload reference and bar look).
#
# $ t d -f sum_load
#
# Year      Hours   %H    DaysEv   %Ev   DaysKA   %KA   Total   Progress
# 2025    1647.82   66%       64    70%     39.5    96%    77%   ███████████▉

module Timetrap
  module Formatters
    class SumLoad
      attr_accessor :output
      include Timetrap::Helpers

      FULL_HOURS_WEEK   = 48
      FULL_HOURS        = FULL_HOURS_WEEK * 52   # yearly hours at 100%
      FULL_EVENT_DAYS   = 91
      FULL_KA_DAYS      = 41

      BAR_WIDTH = 15

      CHAR_NORMAL = "█"
      CHAR_OVER   = "▉"
      CHAR_EMPTY  = "-"

      def fractional_day(seconds)
        (seconds / 3600.0) > 4 ? 1.0 : 0.5
      end

      def initialize(entries)
        self.output = ""

        hours = Hash.new(0)
        event = Hash.new(0)
        ka    = Hash.new(0)

        entries.each do |e|
          next unless e.end
          note = (e.note || "").sub(/#.*$/, "").strip
          year = e.start.year
          hours[year] += e.duration / 3600.0
          day = fractional_day(e.duration)
          event[year] += day if note.include?("@event")
          ka[year]    += day if note.include?("@ka")
        end

        self.output << "Explanation:\n"
        self.output << "  - 100%% workload = %d h/week (%d h/year), %d @event days, %d @ka days per year.\n" %
          [FULL_HOURS_WEEK, FULL_HOURS, FULL_EVENT_DAYS, FULL_KA_DAYS]
        self.output << "  - Total % = average of the three percentages. Days per entry: more than 4h = 1 day, else 0.5 day.\n\n"

        self.output << "  Year      Hours   %H    DaysEv   %Ev   DaysKA   %KA   Total   Progress\n"

        (hours.keys + event.keys + ka.keys).uniq.sort.each do |y|
          pct_h  = hours[y] / FULL_HOURS * 100
          pct_ev = event[y] / FULL_EVENT_DAYS * 100
          pct_ka = ka[y] / FULL_KA_DAYS * 100
          total  = (pct_h + pct_ev + pct_ka) / 3

          filled = [(total / 100 * BAR_WIDTH).floor, BAR_WIDTH].min
          over   = total > 100 ? ((total - 100) / 100 * BAR_WIDTH).round : 0
          bar = CHAR_NORMAL * filled + CHAR_EMPTY * (BAR_WIDTH - filled) + CHAR_OVER * over

          self.output << "  %4s  %9.2f  %3d%%  %8.1f  %4d%%  %7.1f  %4d%%  %5d%%   %s\n" %
            [y, hours[y], pct_h.round, event[y], pct_ev.round, ka[y], pct_ka.round, total.round, bar]
        end
      end
    end
  end
end
