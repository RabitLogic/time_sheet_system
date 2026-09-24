using CommunityToolkit.Mvvm.ComponentModel;

namespace KMH.RecordSheets.ViewModels;

public abstract partial class BaseViewModel : ObservableObject
{
    [ObservableProperty]
    private bool _isBusy;
}
