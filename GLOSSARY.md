# Shelf

Shelf holds files, folders and images together until the user copies, moves or shares them.

## Language

**Staged item**

A file, folder or image currently on the shelf. Removing a staged item leaves the user's original in place.

**Temporary image**

An image Shelf created for a drop that supplied image data without a file. Only that original image belongs to Shelf for the current session.
_Avoid_ `temporary file` for anything supplied by the user.

**Outgoing drag**

The **staged items** and transfer mode captured when a user starts dragging from the shelf. Changes to the shelf or mode during the drag apply to future drags.
