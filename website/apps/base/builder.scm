;;; GNU Guix web site
;;; Initially written by sirgazil who waives all
;;; copyright interest on this file.

(define-module (apps base builder)
  #:use-module (apps base data)
  #:use-module (apps base templates about)
  #:use-module (apps base templates contact)
  #:use-module (apps base templates cuirass)
  #:use-module (apps base templates irc)
  #:use-module (apps base templates contribute)
  #:use-module (apps base templates donate)
  #:use-module (apps base templates graphics)
  #:use-module (apps base templates help)
  #:use-module (apps base templates home)
  #:use-module (apps base templates menu)
  #:use-module (apps base templates security)
  #:use-module (apps base types)
  #:use-module (apps blog utils)
  #:use-module (apps media data)
  #:use-module (haunt artifact)
  #:use-module (haunt html)
  #:use-module (haunt utils)
  #:use-module (srfi srfi-1)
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
  (flatten
   (list (menu-builder)
         (home-builder site posts)
         (help-builder)
         (cuirass-builder)
         (donate-builder)
         (about-builder)
         (contact-builder)
         (irc-builder)
         (contribute-builder)
         (security-builder)
         (graphics-builder))))



;;;
;;; Helper builders.
;;;

(define (about-builder)
  "Return a Haunt page representing the About page of the website."
  (serialized-artifact "about/index.html" (about-t) sxml->html))


(define (contact-builder)
  "Return a Haunt page representing the Contact page of the website."
  (let ((context (list (cons "contact-media" contact-media))))
    (serialized-artifact "contact/index.html" (contact-t context) sxml->html)))


(define (irc-builder)
  "Return a Haunt page with an embedded Kiwi IRC widget."
  (serialized-artifact "contact/irc/index.html" (irc-t) sxml->html))


(define (contribute-builder)
  "Return a Haunt page representing the Contribute page of the website."
  (serialized-artifact "contribute/index.html" (contribute-t) sxml->html))

(define (cuirass-builder)
  "Return a Haunt page representing the Cuirass page of the website."
  (serialized-artifact "cuirass/index.html" (cuirass-t) sxml->html))

(define (donate-builder)
  "Return a Haunt page representing the Donate page of the website."
  (serialized-artifact "donate/index.html" (donate-t) sxml->html))

(define (graphics-builder)
  "Return a Haunt page representing the Graphics page of the website."
  (serialized-artifact "graphics/index.html" (graphics-t) sxml->html))


(define (help-builder)
  "Return a Haunt page representing the Help page of the website."
  (serialized-artifact "help/index.html" (help-t) sxml->html))


(define (home-builder site posts)
  "Return a Haunt page representing the Home page of the website."
  (let ((context
	 (list
	  (cons "screenshots" screenshots)
	  (cons "posts" (posts/latest posts 3))
          (cons "contact-media" (list-head contact-media 3))
          (cons "videos" (take (reverse videos) 4)))))
    (serialized-artifact "guix.html" (home-t context) sxml->html)))


(define (menu-builder)
  "Return a Haunt page representing the website menu."
  (serialized-artifact "menu/index.html" (menu-t) sxml->html))


(define (security-builder)
  "Return a Haunt page representing the Security page of the website."
  (serialized-artifact "security/index.html" (security-t) sxml->html))
