$!
$! APP/MODELS/USER.COM - The User model.
$!
$! Declares the table and the columns that may be mass-assigned, like
$! Laravel's $table and $fillable.  MODEL.COM runs this the first time the
$! model is used.
$!
$       model define User /table=users /fillable=(name,email)
$       exit 1
$!
$!+
$! Description:   The User model.
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
