# text formatter for sum of spent time grouped by events, compared between years.
#
# What it calculates:
#   - Entries are first split by timesheet (sheet), two tables per timesheet.
#   - Entries are grouped by "event name": the note with any "#..." comment removed,
#     all "@tags" stripped out and a trailing year removed (e.g. "Example1_2025 @event #foo"
#     -> "Example1"), so the same event in different years shares one row.
#   - Years are taken from the entry's START date.
#
# Table 1 - hours per event:
#   - One column of hours per year, Total, and the change between the last two years.
#   - Bar = total hours, scaled to the event with the most hours. It is stacked by year,
#     each year with its own character (see the legend printed above the table).
#   - Sorted by total hours, biggest first.
#
# Table 2 - hours per event day:
#   - An event day is counted per tagged entry (@event or @ka) from its duration:
#     more than 4h = 1 day, else 0.5 day. Untagged entries add hours but no days.
#   - Hours/day = all hours of the event / its event days, per year and in total
#     (so preparation time is included). Events without any event day are left out.
#   - Factor (one column per year + FTotal) = hours/day / HOURS_PER_EVENT_DAY (8h).
#     1.0x = an event day costs one working day; 2.5x = 2.5 working days invested per
#     event day, i.e. where time (money) is lost. Above FACTOR_WARN (5x) it is shown in red.
#   - Bar = total hours/day, scaled to the highest value.
#
# $ t d -f sum_events
#
# Timesheet: work
#   Hours per event      (█=2025 ▓=2026)
#   Event      2025   2026   Total   Change   Bar
#   Example1   40.0   55.0    95.0    +15.0   ████████████████████
#
# Dorian Gravier
# https://dgrv.github.io/dorian-gravier/

module Timetrap
  module Formatters
    class SumEvents
      attr_accessor :output
      include Timetrap::Helpers

      BAR_WIDTH   = 20
      YEAR_CHARS  = ["█", "▓", "▒", "░"]   # one per year, cycled
      CHAR_EMPTY  = " "
      COL_WIDTH   = 7
      HOURS_PER_EVENT_DAY = 8     # hours one event day is expected to cost (factor 1.0x)
      FACTOR_WARN         = 5.0  # factor above which the factor is shown in red
      COLOR_WARN          = "\e[31m"
      COLOR_RESET         = "\e[0m"

      def fractional_day(seconds)
        (seconds / 3600.0) > 4 ? 1.0 : 0.5
      end

      def clean_name(note)
        name = (note || "").sub(/#.*$/, "").gsub(/@\S+/, "").strip
        name = name.sub(/[_\s-]*(19|20)\d{2}\z/, "").strip
        name.empty? ? "(no name)" : name
      end

      def year_char(years, year)
        YEAR_CHARS[years.index(year) % YEAR_CHARS.length]
      end

      # Stacked bar: one segment per year, scaled to `max`. Cumulative rounding keeps
      # the total length exact. `values` = { year => number }.
      def stacked_bar(values, years, max)
        return "" if max <= 0
        bar = ""
        cum = 0.0
        prev = 0
        years.each do |y|
          cum += values[y]
          edge = (cum / max * BAR_WIDTH).round
          bar << year_char(years, y) * [edge - prev, 0].max
          prev = [edge, prev].max
        end
        bar
      end

      def fmt(x)
        x.nil? || x.zero? ? "" : "%.1f" % x
      end

      def fmt_change(values, years)
        return "" if years.length < 2
        d = values[years[-1]] - values[years[-2]]
        d.zero? ? "" : "%+.1f" % d
      end

      def legend(years)
        years.map { |y| "#{year_char(years, y)}=#{y}" }.join(" ")
      end

      def initialize(entries)
        self.output = ''
        sheets = entries.inject({}) do |h, e|
          h[e.sheet] ||= []
          h[e.sheet] << e
          h
        end

        sheets.keys.sort.each do |sheet|
          hours = Hash.new { |h, k| h[k] = Hash.new(0.0) }   # name => year => hours
          days  = Hash.new { |h, k| h[k] = Hash.new(0.0) }   # name => year => event days

          sheets[sheet].each do |e|
            note = e.note || ""
            name = clean_name(note)
            year = e.start.year
            hours[name][year] += e.duration / 3600.0
            tagged = note.sub(/#.*$/, "").match?(/@(event|ka)\b/)
            days[name][year] += fractional_day(e.duration) if tagged
          end

          years = hours.values.flat_map(&:keys).uniq.sort
          next if years.empty?
          nw = [hours.keys.map(&:length).max, "Event".length].max

          self.output << "\nTimesheet: #{sheet}\n"

          # ---- Table 1: hours per event ----
          self.output << "\n  Hours per event      (#{legend(years)})\n"
          head = "  %-#{nw}s " % "Event" +
                 years.map { |y| "%#{COL_WIDTH}s" % y }.join +
                 "%#{COL_WIDTH + 1}s%#{COL_WIDTH + 2}s   Bar\n" % ["Total", "Change"]
          self.output << head
          self.output << "  " + "-" * (head.length - 3) + "\n"

          totals = hours.map { |n, h| [n, h.values.sum] }.to_h
          max_total = totals.values.max || 0
          hours.keys.sort_by { |n| [-totals[n], n] }.each do |n|
            self.output << "  %-#{nw}s " % n +
              years.map { |y| "%#{COL_WIDTH}s" % fmt(hours[n][y]) }.join +
              "%#{COL_WIDTH + 1}s%#{COL_WIDTH + 2}s   %s\n" %
                [fmt(totals[n]), fmt_change(hours[n], years), stacked_bar(hours[n], years, max_total)]
          end
          year_totals = years.map { |y| [y, hours.values.sum { |h| h[y] }] }.to_h
          self.output << "  " + "-" * (head.length - 3) + "\n"
          self.output << "  %-#{nw}s " % "Total" +
            years.map { |y| "%#{COL_WIDTH}s" % fmt(year_totals[y]) }.join +
            "%#{COL_WIDTH + 1}s%#{COL_WIDTH + 2}s\n" % [fmt(year_totals.values.sum), fmt_change(year_totals, years)]

          # ---- Table 2: hours per event day ----
          day_names = hours.keys.select { |n| days[n].values.sum > 0 }
          next if day_names.empty?

          rate = lambda do |n, y|
            d = days[n][y]
            d > 0 ? hours[n][y] / d : nil
          end
          total_rate = lambda do |n|
            d = days[n].values.sum
            d > 0 ? hours[n].values.sum / d : 0.0
          end
          max_rate = day_names.map { |n| total_rate.call(n) }.max

          self.output << "\n  Hours per event day  (event day = tagged entry: >4h = 1 day, else 0.5)\n"
          head2 = "  %-#{nw}s " % "Event" +
                  years.map { |y| "%#{COL_WIDTH}s" % y }.join +
                  "%#{COL_WIDTH + 1}s%#{COL_WIDTH + 2}s" % ["Total", "Change"] +
                  years.map { |y| "%#{COL_WIDTH}s" % "D#{y}" }.join + "%#{COL_WIDTH}s" % "DTotal" +
                  "  " + years.map { |y| "%#{COL_WIDTH}s" % "F#{y}" }.join + "%#{COL_WIDTH}s" % "FTotal" +
                  "   Bar (total h/day)\n"
          self.output << head2
          self.output << "  " + "-" * (head2.length - 3) + "\n"

          day_names.sort_by { |n| [-total_rate.call(n), n] }.each do |n|
            yr = years.map { |y| [y, rate.call(n, y)] }.to_h
            change = ""
            if years.length >= 2 && yr[years[-1]] && yr[years[-2]]
              change = "%+.1f" % (yr[years[-1]] - yr[years[-2]])
            end
            # Factor = hours per event day / HOURS_PER_EVENT_DAY. Pad first, then colour
            # (escape codes would break the padding width).
            factor_cell = lambda do |rate_value|
              next " " * COL_WIDTH if rate_value.nil?
              f = rate_value / HOURS_PER_EVENT_DAY
              cell = "%#{COL_WIDTH}s" % ("%.1fx" % f)
              f > FACTOR_WARN ? "#{COLOR_WARN}#{cell}#{COLOR_RESET}" : cell
            end
            factor_str = "  " + years.map { |y| factor_cell.call(yr[y]) }.join + factor_cell.call(total_rate.call(n))
            filled = max_rate > 0 ? (total_rate.call(n) / max_rate * BAR_WIDTH).round : 0
            self.output << "  %-#{nw}s " % n +
              years.map { |y| "%#{COL_WIDTH}s" % fmt(yr[y]) }.join +
              "%#{COL_WIDTH + 1}s%#{COL_WIDTH + 2}s" % [fmt(total_rate.call(n)), change] +
              years.map { |y| "%#{COL_WIDTH}s" % fmt(days[n][y]) }.join +
              "%#{COL_WIDTH}s%s   %s\n" % [fmt(days[n].values.sum), factor_str, YEAR_CHARS[0] * filled]
          end
        end
      end
    end
  end
end
