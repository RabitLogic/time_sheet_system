using KMH.RecordSheets.Models;

namespace KMH.RecordSheets.Services;

/// <summary>工时计算：上下班区间减去与饭点重叠的部分。</summary>
public static class WorkHourCalculator
{
    /// <summary>上下班时长，下班早于上班按跨天算。</summary>
    public static TimeSpan GetDuration(TimeSpan start, TimeSpan end)
        => end >= start ? end - start : end + TimeSpan.FromDays(1) - start;

    /// <summary>净工时（小时）。</summary>
    public static double GetNetHours(TimeSpan start, TimeSpan end, IEnumerable<MealWindow> windows)
    {
        var net = GetDuration(start, end) - GetMealDeduction(start, end, windows);
        return net > TimeSpan.Zero ? net.TotalHours : 0;
    }

    /// <summary>饭点扣除，只扣和工作时段真正重叠的部分。</summary>
    public static TimeSpan GetMealDeduction(TimeSpan start, TimeSpan end, IEnumerable<MealWindow> windows)
    {
        var duration = GetDuration(start, end);
        if (duration <= TimeSpan.Zero)
        {
            return TimeSpan.Zero;
        }

        // 摊到固定基准日上算绝对区间，跨天和跨零点的饭点都能处理
        var anchor = new DateTime(2000, 1, 1);
        var workStart = anchor + start;
        var workEnd = workStart + duration;

        var meals = new List<(DateTime Start, DateTime End)>();

        foreach (var window in windows)
        {
            var length = GetDuration(window.Start, window.End);
            if (length <= TimeSpan.Zero)
            {
                continue;
            }

            // 饭点可能落在工作日的前一天、当天或后一天
            for (var offset = -1; offset <= 1; offset++)
            {
                var mealStart = anchor.AddDays(offset) + window.Start;
                var mealEnd = mealStart + length;

                var overlapStart = mealStart < workStart ? workStart : mealStart;
                var overlapEnd = mealEnd > workEnd ? workEnd : mealEnd;
                if (overlapEnd <= overlapStart)
                {
                    continue;
                }

                meals.Add((overlapStart, overlapEnd));
            }
        }

        if (meals.Count == 0)
        {
            return TimeSpan.Zero;
        }

        // 中餐和晚餐时间有交叠时先合并，避免重复扣
        meals.Sort((a, b) => a.Start.CompareTo(b.Start));

        var total = TimeSpan.Zero;
        var currentStart = meals[0].Start;
        var currentEnd = meals[0].End;

        for (var i = 1; i < meals.Count; i++)
        {
            if (meals[i].Start <= currentEnd)
            {
                if (meals[i].End > currentEnd)
                {
                    currentEnd = meals[i].End;
                }
            }
            else
            {
                total += currentEnd - currentStart;
                currentStart = meals[i].Start;
                currentEnd = meals[i].End;
            }
        }

        total += currentEnd - currentStart;

        return total > duration ? duration : total;
    }
}
