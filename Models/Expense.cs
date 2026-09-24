using SQLite;

namespace KMH.RecordSheets.Models;

/// <summary>一条报销，比如车票、打车。</summary>
[Table("Expenses")]
public class Expense
{
    [PrimaryKey, AutoIncrement]
    public int Id { get; set; }

    [Indexed("IX_Expenses_Month", 1)]
    public int Year { get; set; }

    [Indexed("IX_Expenses_Month", 2)]
    public int Month { get; set; }

    public DateTime Date { get; set; }

    public string Reason { get; set; } = string.Empty;

    public double Amount { get; set; }
}
