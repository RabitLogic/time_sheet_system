using SQLite;

namespace KMH.RecordSheets.Models;

/// <summary>一张月度工时表，年 + 月唯一。</summary>
[Table("MonthSheets")]
public class MonthSheet
{
    /// <summary>模板默认值。</summary>
    public const double DefaultRate = 100;

    public const double DefaultDailyRate = 1000;

    public const string DefaultSubject = "上海电气（昂华自动化有限公司）";

    [PrimaryKey, AutoIncrement]
    public int Id { get; set; }

    [Indexed("IX_MonthSheets_Month", 1, Unique = true)]
    public int Year { get; set; }

    [Indexed("IX_MonthSheets_Month", 2, Unique = true)]
    public int Month { get; set; }

    public string Name { get; set; } = string.Empty;

    public string Project { get; set; } = string.Empty;

    public string Subject { get; set; } = DefaultSubject;

    /// <summary>工时工价，元/小时，按时间模式用。</summary>
    public double Rate { get; set; } = DefaultRate;

    /// <summary>计工方式：true = 按天（一天一笔日薪，不看工时），false = 按上下班时间。</summary>
    public bool ByDay { get; set; }

    /// <summary>日薪，元/天，按天模式用。</summary>
    public double DailyRate { get; set; } = DefaultDailyRate;

    public double Deduction { get; set; }

    public DateTime UpdatedAt { get; set; }

    public MonthSheet Clone() => (MonthSheet)MemberwiseClone();
}
