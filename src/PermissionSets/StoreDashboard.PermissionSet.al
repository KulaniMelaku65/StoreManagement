permissionset 60189 "STOREDASHBOARD"
{
    Assignable = true;
    Caption = 'Store Admin Dashboard';

    // For the user (or service account) that reads the admin dashboard
    // endpoints. Read-only: the endpoints change nothing.
    Permissions =
        tabledata "Store Asset Register" = R,
        tabledata "Store Inventory Register" = R,
        tabledata "Store Asset Category" = R,
        tabledata "Store Inventory Category" = R,
        tabledata "Custom GRN Header" = R,
        tabledata "Custom GRN Lines" = R,
        tabledata "Purchase Header" = R,
        tabledata "Purchase Line" = R,
        tabledata "Purch. Inv. Header" = R,
        tabledata "Purch. Inv. Line" = R,
        tabledata "Employee Items" = R,
        tabledata Employee = R,
        tabledata "Dimension Value" = R,
        tabledata Location = R,
        tabledata Item = R,
        codeunit "Store Dashboard Mgt." = X,
        page "Store Dash. Activity API" = X,
        page "Store Dash. Top Assets API" = X,
        page "Store Dash. Custody API" = X,
        page "Store Dash. Balances API" = X,
        page "Store Dash. Movements API" = X;
}
