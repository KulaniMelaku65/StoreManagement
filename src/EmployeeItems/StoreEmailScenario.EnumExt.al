enumextension 60100 "Store Email Scenario" extends "Email Scenario"
{
    // Lets the admin pick which email account sends the asset request and
    // return emails (Email Accounts > Email Scenarios). If none is assigned,
    // the default account is used.
    value(60100; "Store Asset Approvals")
    {
        Caption = 'Store asset requests and returns';
    }
}
