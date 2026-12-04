pageextension 60188 "Store Dash. Location List Ext" extends "Location List"
{
    layout
    {
        addlast(Control1)
        {
            field("Store Dashboard Group"; Rec."Store Dashboard Group")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies which group this location is counted under on the admin dashboard custody views.';
            }
        }
    }
}
