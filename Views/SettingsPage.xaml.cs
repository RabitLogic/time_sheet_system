using KMH.RecordSheets.ViewModels;

namespace KMH.RecordSheets.Views;

public partial class SettingsPage : ContentPage
{
    readonly SettingsViewModel _viewModel;

    public SettingsPage()
    {
        InitializeComponent();
        BindingContext = _viewModel = ServiceHelper.GetRequiredService<SettingsViewModel>();
    }

    protected override async void OnAppearing()
    {
        base.OnAppearing();
        await _viewModel.InitializeAsync();
    }
}
