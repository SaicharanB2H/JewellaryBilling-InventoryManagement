Jewel Mitra -> LabelPrint Studio (Windows laptop + Android phone)

Uses your installed Studio 2.2.1 renderer and saved barcode.lbl design.
The installation, label and settings files are read only. Changes saved in
Studio are read again for each new print request. One label prints per item,
regardless of the inventory quantity. Both QR and SKU use the item's SKU;
WT uses net weight, formatted to three decimal places in grams.

LAPTOP
1. Connect the TSC printer and save your final settings in LabelPrint Studio.
   Keep the label at data\library\barcode.lbl. SKU text can contain a sample
   such as G-RIN-0001 (or {SKU}); weight can be wt: 21 gms (or {WT} gms).
   Temporary test-and-adjust shifts in Studio's dialog are not persistent.
   Save lasting adjustments as printer offsets or label element positions.
2. Run in PowerShell from the Jewel Mitra project folder:
   powershell -NoProfile -ExecutionPolicy Bypass -File tools\label_print_bridge\start.ps1
   For a test without printing, add -PreviewOnly. Preview is saved in
   tools\label_print_bridge\.local\last-preview.png.
   Or double-click "Start Label Printing.bat" in this folder.
   Double-click "Stop Label Printing.bat" to stop the bridge.
3. Keep the window running. It displays the laptop address and pairing key.
   Edge renders in the background. Studio itself does not need to stay open.
   If Windows asks, allow Python on your private home/shop network.
   If the phone cannot connect, allow the bundled python.exe through Windows
   Firewall on the Private network. The bridge listens on TCP port 8766.

PHONE
1. Install the updated Jewel Mitra APK. Connect to the same Wi-Fi as the laptop.
2. Double-click "Show Pairing QR.bat" on the laptop. In Jewel Mitra open
   Inventory > printer icon > Scan laptop pairing QR. Scan the laptop screen.
   This fills both address and key and checks the connection. You can also
   manually enter the address and pairing key.
   Test the connection and save. Enable "Print when an item is added".
   Automatic printing requires the laptop bridge to be running in normal mode.
3. Add an inventory item. The label screen reports whether it was sent to the
   printer, failed, or is still waiting. Saving inventory is independent of printing.

NO ROUTE TO HOST
QR pairing does not bypass router isolation. If both devices are on the same
Wi-Fi but cannot reach each other, connect the laptop to the phone's hotspot,
run Show Pairing QR again and scan the fresh code (the laptop address changes).
The phone stays on its hotspot; it does not need to join another Wi-Fi network.

RETRIES
"Send / check label" reuses the item request ID so a lost network response
cannot automatically print a duplicate. "Print a new copy" explicitly creates
a new job after confirmation. If a print result is unknown, check the physical
printer before using that button. The Windows spooler accepting a job does
not prove that the printer physically produced a label.

LOCAL DATA
.local stores the pairing key, job ledger and Edge profile; it is gitignored.
Do not delete its job ledger when jobs are pending or their outcome is unknown.
The pairing key is for this private Wi-Fi connection; do not expose this service
on the internet. To change the Studio installation path, edit start.ps1.
Changing layout field conventions requires updating bridge.py's item_label.
