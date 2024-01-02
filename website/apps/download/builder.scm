;;; GNU Guix web site
;;; Initially written by sirgazil who waives all
;;; copyright interest on this file.

(define-module (apps download builder)
  #:use-module (apps download templates download)
  #:use-module (apps download templates download-latest)
  #:use-module (apps download data)
  #:use-module (haunt html)
  #:use-module (haunt artifact)
  #:export (builder))


;;;
;;; Application builder.
;;;

(define (builder site posts)
  "Return the list of web resources that compose the app.

   This procedure is a Haunt builder procedure.

   SITE (<site>)
     A site object that defines all the properties of the website. See
     Haunt <site> objects for more information.

   POSTS (list of <post>)
     A list of post objects that represent articles from the blog. See
     Haunt <post> objects for more information.

   RETURN (list of <artifact>)
     A list of artifacts that represent the web resources of the
     application. See Haunt <artifact> type for more information."
  (list (download-builder)
        (download-latest-builder)))



;;;
;;; Helper builders.
;;;
(define (download-latest-builder)
  (serialized-artifact "download/latest/index.html"
                       (download-latest-t)
                       sxml->html))

(define (download-builder)
  "Return a Haunt page representing the Download page of the website."
  (let ((context
	 (list
	  (cons "downloads" system-downloads))))
    (serialized-artifact "download/index.html"
                         (download-t context)
                         sxml->html)))
