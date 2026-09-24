using System.Windows.Input;
using KMH.RecordSheets.Models;
using KMH.RecordSheets.Services;

namespace KMH.RecordSheets.ViewModels;

/// <summary>报销列表里的一条。</summary>
public sealed class ExpenseItem
{
    public required Expense Expense { get; init; }

    public ICommand? DeleteCommand { get; init; }

    public string DateText => Expense.Date.ToString("MM-dd");

    public string ReasonText => string.IsNullOrWhiteSpace(Expense.Reason) ? "（未填事由）" : Expense.Reason;

    public string AmountText => $"{Format.Money(Expense.Amount)} 元";
}
