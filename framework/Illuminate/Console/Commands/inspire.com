$!
$! INSPIRE.COM - ARTISAN INSPIRE
$!
$! Usage:  ARTISAN INSPIRE
$!
$       verify = f$trnlnm("LARAVEL$VERIFY")
$       old_verify = f$verify(verify)
$       status = 1
$       on error then goto fail
$       quotes = "Simplicity is the ultimate sophistication.~Leonardo da Vinci|" + -
            "Very little is needed to make a happy life.~Marcus Aurelius|" + -
            "Well begun is half done.~Aristotle|" + -
            "Act only according to that maxim whereby you can, at the same " + -
            "time, will that it should become a universal law.~Immanuel Kant|" + -
            "Nothing worth having comes easy.~Theodore Roosevelt|" + -
            "The whole future lies in uncertainty: live immediately.~Seneca|" + -
            "It is never too late to be what you might have been.~George Eliot|" + -
            "If you can't explain it simply, you don't understand it well " + -
            "enough.~Albert Einstein|" + -
            "Simplicity is an acquired taste.~Katharine Gerould|" + -
            "Order your soul. Reduce your wants.~Augustine"
$!
$!      Each entry is "quote~author"; F$ELEMENT delimiters are one character.
$!
$       count = 11
$       hundredth = f$integer(f$cvtime(, , "HUNDREDTH"))
$       pick = hundredth - (hundredth / count) * count
$       write sys$output ""
$       quote = f$element(pick, "|", quotes)
$       write sys$output "  """, f$element(0, "~", quote), """"
$       write sys$output "  - ", f$element(1, "~", quote)
$       write sys$output ""
$       goto exit
$fail:
$       status = $status
$exit:
$       exit status + (0 * f$verify(old_verify))
$!
$!+
$! Description:   Display an inspiring quote
$! Author:        Laravel for DCL contributors
$! Date written:  3-DEC-2026
$! Modification history:
$!     3-DEC-2026  0.0.1  Initial version.
$!-
