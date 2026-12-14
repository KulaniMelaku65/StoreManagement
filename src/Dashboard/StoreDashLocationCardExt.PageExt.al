pageextension 60187 "Store Dash. Location Card Ext" extends "Location Card"
{
    layout
    {
        addlast(General)
        {
            field("Store Dashboard Group"; Rec."Store Dashboard Group")
            {
                ApplicationArea = All;
                ToolTip = 'Specifies which group this location is counted under on the admin dashboard custody views: Fortune Warehouse, Beherawi Store, HQ, Region, Franchise Shop or Terminal. Leave it Unassigned to have it worked out from the words in the location code and name.';
            }
        }
    }
}
