




                         Laravel for DCL
                         User's Guide and Software Product Description


                         Order Number: AA-LFDCL-TE


                         The PHP framework for web artisans,
                         for people who type SET DEFAULT.

                         Uptime measured in years.
                         Throughput measured in minutes.


      Revision/Update Information:   This is a new manual.

      Operating System:              OpenVMS Alpha, Integrity or x86-64,
                                     Version 8.4 or higher; or anything
                                     that runs the DCL interpreter

      Software Version:              Laravel for DCL Version 0.0-1
                                     (ZeroVer: not for production, now
                                     or ever)





                         Laravel for DCL contributors
                         3 December 2026

  ____________________________________________________________________________

  IMPORTANT NOTICE

      Laravel for DCL is an unofficial, satirical project.  It is not
      affiliated with, endorsed by, or known to Laravel, Laravel Holdings
      Inc., Taylor Otwell, VMS Software Inc., or anyone who has ever had
      to maintain a production DCL procedure.  "Laravel" is a trademark of
      its owner.  No Laravel code was harmed in the making of this
      product; none is in it.

      The framework runs.  The tests pass.  The kit installs.  We are as
      surprised as you are.

  ____________________________________________________________________________

  CONTENTS

      Preface
      1    Product Disclosures
      2    Why DCL?
      3    Performance
      4    A Taste of Laravel for DCL
      5    Requirements
      6    Installing on OpenVMS
      7    Running Elsewhere: the DCL Interpreter
      8    Getting Started
      9    Serving Requests
      10   Testing
      11   How It Works
      12   Directory Structure
      13   Laravel to DCL Reference
      14   Coding Standards
      15   Roadmap
      16   Frequently Asked Questions
      17   Contributing
      18   Removing the Product
      19   Kit Contents
      20   Release Notes for Version 0.0-1
      21   License


  ____________________________________________________________________________

  PREFACE

  Intended Audience

      This manual is for web artisans who have wondered what Laravel would
      be like with fewer characters per line and more dollar signs per
      file, and for OpenVMS system managers who have wondered what a
      routing table is.

  Document Structure

      Chapters 1 to 4 explain what this is and why.  Chapters 5 to 10
      install it and use it.  Chapters 11 to 14 are for people who intend
      to read the code, a group we have not yet met.

  Conventions

      $           The DCL prompt.  Type what follows it.
      %           A Linux, macOS or Windows shell prompt (Chapter 7).
      Ctrl/Y      Hold Ctrl and press Y.  The interpreter takes Ctrl/C.
      [.APP]      A subdirectory of the current directory, written the
                  OpenVMS way.  app/ means the same thing, written the
                  other way.
      UPPERCASE   Commands and file names in the text, by tradition.  DCL
                  does not care, except when it does (Section 8.1).


  ____________________________________________________________________________

  1  PRODUCT DISCLOSURES

      Disclosure                       Status
      -------------------------------  ---------------------------------------
      Is it production ready?          See the version number.
      Version                          0.0-1.  ZeroVer: the only versioning
                                       scheme that tells the truth.
      Runs on OpenVMS?                 Built and packaged for it.  Tested
                                       with the DCL interpreter on a laptop,
                                       which is the most OpenVMS thing that
                                       laptop has ever done.
      Uses PHP?                        No.
      Uses arrays?                     DCL has none.  See Chapter 11.
      Requests per second              Fewer than one.  See Chapter 3.
      Dollar signs in the framework    About 9,000.  Every line starts with
                                       one.
      Lines of DCL                     7,826, of which 1,950 are comments.
      Lines of PHP                     0.
      Follows a coding standard?       Yes, Eight-Cubed's DCL standards,
                                       which is more than most PHP can say.
      Has anyone run it on a VAX?      Not yet.  Please write.


  ____________________________________________________________________________

  2  WHY DCL?

      Every VMS system since the first one shipped, in 1978, has come with
      a scripting language, a process model and a record management
      system.  (It was VAX/VMS then; the "Open" came in 1992.)  Add TCP/IP
      Services, a separately licensed layered product that began life as
      UCX, the Ultrix Communications Extensions, because the native network
      was, and is, DECnet.  That is a web framework, waiting.  Nobody was
      going to wait any longer.

      Feature              PHP                    DCL
      -------------------  ---------------------  ----------------------------
      Variables            $name                  name.  The $ is in front of
                                                  every line instead.
      Comments             //                     $!
      Line continuation    Not needed             A hyphen.  Always a hyphen.
      Arrays               Yes                    No.  Strings with ASCII 30
                                                  and 31 in them.
      Exceptions           throw                  A condition value with the
                                                  error severity and the
                                                  inhibit bit set.
      Truthiness           Famously confusing     Odd numbers are true.  So
                                                  are strings beginning with
                                                  Y or T.  "yesterday" is
                                                  true.
      Type juggling        Famously confusing     "1" + 1 is 2.  "1" + "1" is
                                                  "11".  Easy.
      Templates            Blade, compiled to     Blade, compiled to DCL
                           PHP
      Package manager      Composer               BACKUP/SAVE_SET, and PCSI
      Concurrency          PHP-FPM workers        One OpenVMS process per
                                                  request, as the TCP/IP
                                                  auxiliary server intended
      Database             MySQL, PostgreSQL,     RMS indexed files.  Already
                           SQLite                 installed.  Since V1.0.
      Case sensitivity     Yes                    Optional, and rarely chosen
      Clustering           Load balancers         VMScluster, since 1983.  We
                                                  do not use it.  It is just
                                                  nice to know.


  ____________________________________________________________________________

  3  PERFORMANCE

      Measured with curl, ten sequential requests each, against ARTISAN
      SERVE, on a laptop, with a debug build of the DCL interpreter.  Every
      request creates a process, reads the .ENV file, loads the
      configuration, registers the routes, compiles nothing (views are
      cached), and exits.

      Endpoint            Time per request    Requests per second
      ------------------  ------------------  -------------------
      GET /up             601 ms              1.66
      GET /api/status     1,178 ms            0.85
      GET /hello/World    1,206 ms            0.83
      GET /               1,284 ms            0.78

      Compared with Laravel:

                                     Laravel for DCL     Laravel (PHP)
      -----------------------------  ------------------  ------------------
      Requests per second            0.78                Many
      Processes created per request  1                   0
      Opcode cache                   No                  Yes
      Lines per controller method    4                   3
      Framework lines in DCL         7,826               0
      Records per table, practical   Hundreds            Billions
      Uptime, historically           Years               Until the next
                                                         critical CVE.
                                                         So, a quarter.

      The numbers are real.  We checked them twice, hoping they were wrong.


  ____________________________________________________________________________

  4  A TASTE OF LARAVEL FOR DCL

  4.1  Routing (ROUTES/WEB.COM)

      $       route get "/" "WelcomeController@index" /name=home
      $       route get "/hello/{name?}" "view hello"
      $       route get "/users/{id}" "UserController@show" /name=users.show
      $       route post "/users" "UserController@store" /name=users.store
      $       route delete "/users/{id}" "UserController@destroy"
      $       route view "/about" about
      $       route redirect "/home" "/"
      $       route group /prefix=admin /middleware=auth /name=admin.
      $           route get "/dashboard" "response make ""Welcome."""
      $       route end

      ARTISAN ROUTE:LIST shows them, dots and all:

      GET|HEAD  /users/{id} .............. users.show > UserController@show
      POST      /users ................. users.store > UserController@store

  4.2  Controllers (APP/HTTP/CONTROLLERS/USERCONTROLLER.COM)

      A controller is a procedure; a method is a subroutine.  Route
      parameters arrive as local symbols.

      $       call 'p1'
      $       exit $status
      $!
      $show: subroutine
      $       model find_or_fail user User 'id'
      $       view users.show
      $       exit $status
      $       endsubroutine
      $!
      $store: subroutine
      $       validate name  "required|string|max:50" -
                       email "required|email|unique:users,email"
      $       name = validated_name
      $       email = validated_email
      $       model create user User name email
      $       redirect /route=users.show 'user_id'
      $       exit $status
      $       endsubroutine

  4.3  Models (APP/MODELS/USER.COM)

      $       model define User /table=users /fillable=(name,email)

      A table is an RMS indexed file keyed on a ten-digit id.  A model
      fills symbols: USER_NAME, USER_EMAIL, USER_CREATED_AT.  A collection
      is one symbol, records separated by ASCII 30, fields by ASCII 31,
      with USERS_COUNT and USERS_FIELDS beside it.

      $       model all users User
      $       model where admins User role "admin"
      $       model find user User 42
      $       model update User 42 name
      $       model delete User 42

  4.4  Migrations (DATABASE/MIGRATIONS)

      $up: subroutine
      $       schema create users name email /timestamps
      $       exit $status
      $       endsubroutine
      $!
      $down: subroutine
      $       schema drop users
      $       exit $status
      $       endsubroutine

      $ artisan migrate

         INFO   Running migrations.

        2026_12_03_000000_create_users_table ................. 50ms DONE

  4.5  Blade (RESOURCES/VIEWS/HELLO.BLADE)

      @extends('layouts.app')

      @section('content')
      @isset(name)
      @if (name .nes. "")
      <h1>Hello, {{ name }}!</h1>
      @endif
      @endisset
      @foreach (user in users)
      <li>{{ loop_iteration }}. {{ user.name }}</li>
      @endforeach
      @dcl
      greeting = "Expressions are DCL: " + f$getsyi("NODENAME")
      @enddcl
      @endsection

      {{ }} escapes, {!! !!} does not, {{-- --}} is a comment, and @dcl is
      @php.  Templates compile to command procedures in
      [.STORAGE.FRAMEWORK.VIEWS], recompiled when the source is newer.

  4.6  Middleware (APP/HTTP/MIDDLEWARE/AUTHENTICATE.COM)

      A middleware is called with P1 = HANDLE before the action and
      P1 = AFTER once it has run.  Answering during HANDLE ends the
      request there.

      $       if p1 .nes. "HANDLE"
      $       then
      $           goto exit
      $       endif
      $       request header authorization "Authorization" ""
      $       if authorization .nes. "Bearer " + app_key
      $       then
      $           abort 401
      $       endif

  4.7  Errors

      ABORT 404 renders RESOURCES/VIEWS/ERRORS/404.BLADE if there is one,
      or JSON if the client asked for it.  Internally it is a condition
      value with the inhibit bit set, unwinding every procedure level to
      the HTTP kernel, which is how exceptions were always meant to work.

  4.8  Artisan

      $ artisan list
      $ artisan about
      $ artisan route:list
      $ artisan make:controller PostController
      $ artisan make:model Post /migration           ! or --migration
      $ artisan migrate:fresh
      $ artisan tinker
      > write sys$output f$getsyi("NODENAME")
      $ artisan inspire

        "Very little is needed to make a happy life."
        - Marcus Aurelius

      Qualifiers are DCL's (/MIGRATION, /NOMIGRATION) or Laravel's
      (--migration, --no-migration); both work.

  4.9  Tests (TESTS/FEATURE/USERTEST.COM)

      $test_a_user_can_be_created: subroutine
      $       test post "/users" "name=Grace+Hopper&email=grace%40navy.mil"
      $       assert redirect "/users/1"
      $       test get "/users/1"
      $       assert see "Grace Hopper"
      $       endsubroutine

      $ artisan test

         PASS  Tests\Unit\ExampleTest
        + that true is true                                       0.01s

         PASS  Tests\Feature\UserTest
        + a user can be created                                   1.41s

        Tests:    19 passed (39 assertions)
        Duration: 10.97s


  ____________________________________________________________________________

  5  REQUIREMENTS

      Component           Supported
      ------------------  --------------------------------------------------
      Operating system    OpenVMS Alpha, Integrity or x86-64, V8.4 or later.
                          VAX: untested, and spiritually supported.
      Network             VSI TCP/IP Services, a layered product with a
                          license of its own (for ARTISAN SERVE and
                          production services).  Not needed for tests.
                          MultiNet and TCPware are not supported: ARTISAN
                          SERVE speaks the TCPIP command.
      Disk                ODS-5, for names such as .env.example and
                          .gitignore, and for Laravel's mixed case.
      Privileges          None to develop.  OPER for ARTISAN SERVE.  SYSPRV
                          and SYSNAM to install for the whole system.
      Elsewhere           The DCL interpreter (Chapter 7) and Rust.
      Patience            Required.


  ____________________________________________________________________________

  6  INSTALLING ON OPENVMS

  6.1  From the PCSI Kit (Recommended)

      $ PRODUCT INSTALL LARAVEL /SOURCE=dev:[dir] /PRODUCER=LFDCL

      The kit, LFDCL-VMS-LARAVEL-V0000-1-1.PCSI (or .PCSI$COMPRESSED), is
      architecture-independent: its base system is VMS.  It installs the
      product in SYS$COMMON:[LARAVEL] and its startup procedures in
      SYS$STARTUP, then runs the installation verification procedure
      (Chapter 10).  Then add this line to SYS$MANAGER:SYSTARTUP_VMS.COM:

      $ @SYS$STARTUP:LARAVEL$STARTUP.COM

      and this one to SYS$MANAGER:SYLOGIN.COM:

      $ @LARAVEL$ROOT:[KIT]LARAVEL$SYMBOLS.COM

  6.2  From the ZIP Archive or the BACKUP Saveset

      $ UNZIP "-V" LARAVEL-FOR-DCL-0_0_1.ZIP              ! or:
      $ BACKUP LARAVEL-0_0_1.BCK/SAVE_SET [...]*.*;*/NEW_VERSION
      $ SET DEFAULT [.LARAVEL]
      $ @[.KIT]INSTALL                              ! SYS$COMMON:[LARAVEL]

      INSTALL.COM copies the kit, protects it W:RE, puts the startup
      procedures in SYS$STARTUP and defines the logical names.  Add the
      same two lines as in 6.1.

  6.3  Without Privileges, in Your Own Directory

      $ SET DEFAULT [.LARAVEL]
      $ @[.KIT]INSTALL "" PROCESS

      The logical names go in your process table; INSTALL.COM shows the
      line to add to your LOGIN.COM.

  6.4  Logical Names and Commands

      LARAVEL$ROOT          The kit (rooted, concealed).
      LARAVEL$FRAMEWORK     The framework, shared by applications made with
                            LARAVEL NEW /NOVENDOR.
      LARAVEL$VERIFY        Define it as 1 to trace every framework
                            procedure with SET VERIFY.  Bring a large
                            terminal.
      LARAVEL               Foreign command for the installer.
      ARTISAN               @SYS$DISK:[]ARTISAN.COM, so that "$ artisan
                            serve" works as it does elsewhere.

      Inside a running application the framework defines LARAVEL$APP (the
      application, rooted), LARAVEL$ILLUMINATE (a search list of the
      framework's components), LARAVEL$VIEWS, LARAVEL$MIDDLEWARE and
      LARAVEL$COMMANDS (search lists, the application first), and removes
      them when it ends.


  ____________________________________________________________________________

  7  RUNNING ELSEWHERE: THE DCL INTERPRETER

      For development, Laravel for DCL runs on Linux, macOS and Windows
      with the DCL interpreter, which emulates enough of OpenVMS (DCL,
      lexical functions, RMS files, logical names, TCP/IP Services) to fool
      a framework.  It needs Rust (https://rustup.rs).

  7.1  Install the Interpreter

      % git clone https://github.com/tyree731/dcl.git
      % cd dcl
      % cargo build --release
      % export PATH="$PWD/target/release:$PATH"   # dcl is now a command

  7.2  Make and Run an Application

      % cd laravel-for-dcl                          # this repository
      % dcl laravel.com new blog
      % cd blog
      % dcl artisan.com serve                       # http://localhost:8000
      % dcl artisan.com test
      % dcl artisan.com make:controller PostController

      Or work in [.SKELETON] of the repository itself, which finds the
      framework beside it without vendoring it.  Copy .env.example to .env
      first.

  7.3  How the Host Looks from DCL

      o  Files are on DKA0:, which is the host's root directory:
         /home/you/blog is DKA0:[HOME.YOU.BLOG].
      o  Lower-case host names appear in upper case, as on ODS-2; names in
         mixed case keep it, as on ODS-5.  Look-ups ignore case.
      o  File versions exist: KEY:GENERATE writes .ENV;2 and purges.
      o  ARTISAN SERVE defines a real service: each connection gets a new
         interpreter process with F$MODE() = "NETWORK", whose output goes
         to SYS$LOGIN:LARAVEL_RUN.LOG (your home directory).
      o  Ctrl/C is Ctrl/Y.

  7.4  Test the Framework and Build the Kits

      % dcl tests/run_tests.com                     # framework + skeleton
      % dcl kit/BUILD_KIT.COM stage                 # dist/stage and the
                                                    # PCSI description

      The interpreter has no PRODUCT or BACKUP, so on the host run BUILD_KIT
      STAGE, which stops after staging: enough to check what a kit holds.
      To make the PCSI kit and the saveset, copy the repository to OpenVMS
      and run @[.KIT]BUILD_KIT there.


  ____________________________________________________________________________

  8  GETTING STARTED

      $ laravel new blog                ! makes [.BLOG], vendors the framework,
                                        ! makes .ENV and a key, migrates
      $ set default [.blog]
      $ artisan serve                   ! http://this-node:8000/ (Ctrl/Y ends)

      LARAVEL NEW takes /NOVENDOR (use the system-wide framework instead of
      a copy), /NOMIGRATE and /FORCE.  Then edit ROUTES/WEB.COM, add a
      controller with ARTISAN MAKE:CONTROLLER, a view in RESOURCES/VIEWS,
      and refresh your browser.  Then wait for it.

      Configuration is in [.CONFIG] (APP.COM, DATABASE.COM, LOGGING.COM),
      read from .ENV the way Laravel does: a logical name of the same name
      overrides .ENV, which overrides the default.

      $       config set app.name "Laravel" /env=APP_NAME
      $       config get name app.name
      $ artisan config:show app

  8.1  Quote Your Values

      DCL upper-cases every parameter that is not in quotes, before the
      framework ever sees it.  This is the first thing that will bite a
      Laravel developer, and it bites quietly:

      $       model where admins User role admin      ! finds role "ADMIN"
      $       model where admins User role "admin"    ! finds role "admin"

      The first finds nothing, and says so by returning an empty
      collection, which is also what it would say if you had no admins.
      Quote every literal whose case matters: a WHERE value, text for a
      response, a URL, a request header's default.  To pass a symbol's
      value, quote that too: "''role'".

      What needs no quotes: symbol names (in MODEL CREATE USER User NAME
      EMAIL, NAME and EMAIL name symbols, whose values are used as they
      are), and names the framework matches without regard to case: view
      names, route names, model names, column names and qualifiers such
      as /ROUTE=users.show.

      Two more things DCL will do to you:

      o  Do not name a column STATUS.  MODEL CREATE reads each column from
         the symbol of the same name, and every procedure already has a
         STATUS: its exit status.  Nor name a symbol after a helper (FILE,
         ROUTE, VIEW, TEST and the rest): a local symbol hides the command
         in every procedure called from that level.
      o  A controller method is a CALL subroutine, and GOSUB cannot leave
         one.  Share code between methods with another CALL subroutine,
         which hands its results back in global symbols.


  ____________________________________________________________________________

  9  SERVING REQUESTS

  9.1  Development: ARTISAN SERVE

      ARTISAN SERVE defines a TCP/IP Services service named LARAVEL on port
      8000 (APP_PORT in .ENV, or /PORT=n) that runs [.PUBLIC]INDEX.COM in a
      network process per connection, under your user name, and shows the
      access log until Ctrl/Y, when it removes the service again.

         INFO   Server running on [http://localhost:8000].

        Press Ctrl/Y (Ctrl-C) to stop the server

        2026-12-03 15:05:27 GET    /about 200
        2026-12-03 15:05:28 GET    /admin/dashboard 401

  9.2  Production: a Permanent Service

      $ @LARAVEL$ROOT:[KIT]LARAVEL$SERVICE DEFINE BLOG dev:[web.blog] 80 -
            LARAVEL 8

      This puts the service in the permanent services database, so TCP/IP
      Services starts it at boot.  Create the LARAVEL account first: no
      privileges, read access to the application and the framework, write
      access to [.STORAGE] and [.DATABASE.DATA].  Its SYS$LOGIN:BLOG_RUN.LOG
      collects the access log and errors.  Put a real web server in front
      of it.  Better still, do not do this at all.

  9.3  Maintenance Mode

      $ artisan down                    ! every request gets 503
      $ artisan up


  ____________________________________________________________________________

  10  TESTING

      $ artisan test                        ! the application's tests
      $ artisan test /filter=user           ! some of them
      $ @LARAVEL$ROOT:[TESTS]RUN_TESTS      ! the framework's, then the
                                            !   skeleton's
      $ @LARAVEL$ROOT:[KIT]LARAVEL$IVP      ! installation verification

      A test file is any *TEST.COM under [.TESTS]; each subroutine whose
      name starts with test_ is a test.  TEST GET, POST, PUT, PATCH,
      DELETE and JSON send simulated requests through the real HTTP
      kernel, with no network; ASSERT STATUS, OK, SEE, DONT_SEE, REDIRECT,
      HEADER, EQUALS and TRUE check the answer.  Each file gets a fresh
      database, as with RefreshDatabase.

      The report is Laravel's: a PASS or FAIL badge per file, then a mark
      per test with its time on the right, unit tests first.  Failures are
      listed after the last file, each as "FAILED Tests\Feature\UserTest
      > a user can be created" and the assertion that failed; then come
      the totals.  On a terminal it is in color; /ANSI and /NOANSI (or
      --ansi and --no-ansi) force that either way.  A passed test is
      marked with a check mark and a failed one with a cross where DCL
      speaks UTF-8 (the DCL interpreter does), and with + and x on
      OpenVMS, where a VT220 would show you three characters of nonsense.
      /STOP_ON_FAILURE stops after the first file that fails.

      The IVP makes a scratch application in SYS$SCRATCH with LARAVEL NEW,
      runs both suites against it and deletes it.


  ____________________________________________________________________________

  11  HOW IT WORKS

  11.1  A Request

      1.  TCP/IP Services accepts the connection and creates a network
          process running [.PUBLIC]INDEX.COM, with the client on SYS$NET.
      2.  INDEX.COM runs [.BOOTSTRAP]APP.COM, which finds the framework
          (vendored, LARAVEL$FRAMEWORK, or beside the application),
          defines the logical names, reads .ENV and the configuration,
          and names the routes and middleware.
      3.  The HTTP kernel (FOUNDATION/HTTPKERNEL.COM) reads the request
          from SYS$NET, checks maintenance mode and the health route
          (/up), loads ROUTES/WEB.COM and API.COM, and dispatches.
      4.  The router matches the path, makes each route parameter a local
          symbol, runs the middleware's HANDLE, calls the controller's
          subroutine, then the middleware's AFTER.
      5.  The response is written to a scratch file as it is made, then
          sent on SYS$NET with its status line and headers.  The process
          exits.  Every request starts from nothing, which is very
          stateless of it.

  11.2  The Ideas, Mapped

      Helpers are global symbols defined as foreign commands (route,
      view, request, response, model, validate, config, logger, str, ...)
      that run a framework procedure.  They take DCL qualifiers or
      Laravel's --options, and return results in global symbols named by
      the caller: MODEL FIND USER User 42 makes USER, USER_NAME and so on.

      Exceptions are condition values.  ABORT and a failed VALIDATE exit
      with an error status that has the inhibit bit set, so that DCL's
      default ON ERROR handling unwinds every procedure level at once and
      prints nothing.  The HTTP kernel catches it with SET NOON.

      Arrays are strings.  Lists separate items with commas; collections
      separate records with ASCII 30 and fields with ASCII 31.

      Blade compiles to DCL.  Echoes become WRITE commands on the response
      channel; @foreach bodies become GOSUB subroutines; @extends and
      @section capture text in scratch files.

      Eloquent is RMS.  A table is an indexed file whose first ten
      characters are the zero-padded id (the primary key); the columns
      follow, separated by ASCII 31; TABLE.SCHEMA lists their names.

      Configuration lives in symbols (LV_CFG_APP$NAME); CONFIG:CACHE
      writes them to a procedure in [.BOOTSTRAP.CACHE], as Laravel writes
      a PHP file.  ROUTE:CACHE does the same for the routes.


  ____________________________________________________________________________

  12  DIRECTORY STRUCTURE

      An application (the skeleton):

      [.BLOG]
          .env, .env.example
          ARTISAN.COM                        the Artisan console
          [.APP.HTTP.CONTROLLERS]            UserController.com, ...
          [.APP.HTTP.MIDDLEWARE]             Authenticate.com
          [.APP.MODELS]                      User.com
          [.APP.CONSOLE.COMMANDS]            your Artisan commands
          [.BOOTSTRAP]                       APP.COM: configures the app
          [.CONFIG]                          APP.COM, DATABASE.COM, ...
          [.DATABASE.MIGRATIONS]             2026_12_03_000000_create_...
          [.DATABASE.DATA]                   the RMS tables
          [.PUBLIC]                          INDEX.COM: the front controller
          [.RESOURCES.VIEWS]                 *.BLADE
          [.ROUTES]                          WEB.COM, API.COM, CONSOLE.COM
          [.STORAGE.LOGS]                    LARAVEL.LOG
          [.STORAGE.FRAMEWORK]               compiled views, caches
          [.TESTS.FEATURE], [.TESTS.UNIT]    ExampleTest.com, ...
          [.VENDOR.LARAVEL.FRAMEWORK]        the framework, vendored

      The framework:

      [.FRAMEWORK.ILLUMINATE]
          [.CONFIG]        Repository.com          config
          [.CONSOLE]       Components.com, Generator.com, [.COMMANDS]
          [.DATABASE]      Model.com, Schema.com, Migrator.com
          [.FOUNDATION]    Application.com, HttpKernel.com, ConsoleKernel.com
          [.HTTP]          Request.com, Response.com, [.MIDDLEWARE]
          [.LOG]           Logger.com
          [.ROUTING]       Router.com
          [.SUPPORT]       Args.com, Env.com, Filesystem.com, Str.com
          [.TESTING]       TestCase.com
          [.VALIDATION]    Validator.com
          [.VIEW]          ViewFactory.com, BladeCompiler.com
      [.FRAMEWORK.RESOURCES.VIEWS.ERRORS]   error pages
      [.FRAMEWORK.STUBS]                    for the make: commands


  ____________________________________________________________________________

  13  LARAVEL TO DCL REFERENCE

      Laravel                               Laravel for DCL
      ------------------------------------  -----------------------------------
      php artisan serve                     $ artisan serve
      Route::get('/u/{id}', [C::class,      route get "/u/{id}" "C@show" -
        'show'])->name('u.show')              /name=u.show
      Route::prefix('admin')->group(...)    route group /prefix=admin ...
                                            route end
      Route::view('/about', 'about')        route view "/about" about
      route('users.show', $id)              route url url users.show 'id'
      $request->input('name', 'Guest')      request input name "name" "Guest"
      $request->header('Accept')            request header accept "Accept"
      $request->validate([...])             validate name "required|max:50"
      view('users.show')                    view users.show
      response()->json([...])               response json name=sym count=n
      redirect()->route('users.index')      redirect /route=users.index
      back()                                redirect /back
      abort(404)                            abort 404
      User::all()                           model all users User
      User::findOrFail($id)                 model find_or_fail user User 'id'
      User::where('role', 'admin')->get()   model where admins User role -
                                              "admin"
      User::create($data)                   model create user User name email
      Schema::create('users', ...)          schema create users name -
                                              /timestamps
      config('app.name')                    config get name app.name
      env('APP_KEY')                        env key APP_KEY
      Log::info('Hello')                    logger info "Hello"
      Str::slug($title)                     str slug slug title
      $this->get('/')->assertOk()           test get "/"   then   assert ok
      Exceptions                            Condition values, inhibit bit set
      Arrays and collections                Strings with ASCII 30 and 31
      The service container                 Logical name search lists
      Facades                               Global symbols (foreign commands)
      Composer                              BACKUP, PCSI, COPY_TREE.COM
      vendor/laravel/framework              [.VENDOR.LARAVEL.FRAMEWORK]
      PHP-FPM                               The TCP/IP auxiliary server
      dd($x)                                $ show symbol x


  ____________________________________________________________________________

  14  CODING STANDARDS

      The framework follows the DCL standards of Eight-Cubed
      (https://www.eight-cubed.com/articles/dcl_standards.html):

      o  Lower-case code; commands start in column 9, indented four more
         for each level; labels flush left; comments ($!) flush left.
      o  Block IF only, never the one-line form; no labels inside a block.
      o  One exit, which restores verification:
             $exit:
             $       exit status + (0 * f$verify(old_verify))
      o  SET VERIFY on request: define LARAVEL$VERIFY.
      o  Lexical functions rather than PIPE or temporary files; F$UNIQUE
         when a temporary file cannot be helped.
      o  The description, author and history in a block after the exit.

      And some of our own, learned the hard way:

      o  Every framework symbol starts LV_, and every procedure's own
         locals have a prefix of their own (LV_RT_ in the router).  DCL
         local symbols are visible to every procedure called from their
         level, so a local named FILE in ARTISAN TEST quietly replaces the
         FILE command in every procedure the test calls.  We found out.
      o  Values that may hold quotes go by name, not by value.
      o  Helpers return results in global symbols, and ARGS.COM saves and
         restores the parsed arguments per procedure depth, because the
         results are global and helpers call helpers.
      o  F$SEARCH with the same spec twice answers "" the second time; use
         FILE EXISTS, which drains its own search stream.
      o  .AND. and .OR. do not short-circuit, + and - have equal
         precedence, and F$EDIT will not change the case of quoted text.
      o  A DEFINE/USER_MODE redirection lasts only until the next image;
         SHOW SYMBOL is not an image.


  ____________________________________________________________________________

  15  ROADMAP

      Feature                       Status                Notes
      ----------------------------  --------------------  ---------------------
      Routing, middleware           Shipped
      Blade                         Shipped               Compiles to DCL
      Eloquent                      Shipped               RMS indexed files
      Migrations                    Shipped
      Validation                    Shipped
      Artisan                       Shipped               32 commands
      PCSI kit                      Shipped
      Queues                        Under consideration   SUBMIT/QUEUE=
                                                          SYS$BATCH
      Task scheduling               Under consideration   SUBMIT/AFTER, older
                                                          than most of cron's
                                                          users
      Sessions and cookies          Planned
      Authentication                Planned               Rights identifiers
      Mail                          Planned               MAIL, of course
      Horizon                       Not needed            MONITOR SYSTEM
      Octane                        Not on the roadmap    Keeping processes
                                                          alive would miss the
                                                          point
      Livewire                      Not on the roadmap
      VAX support                   Under consideration   Please write
      Version 1.0                   Not on the roadmap    See ZeroVer


  ____________________________________________________________________________

  16  FREQUENTLY ASKED QUESTIONS

      Is this production ready?
          The version number is 0.0-1, and will stay there.

      Why DCL?
          It was there, on every VMS system since 1978, and nobody had
          asked it.

      Can I use it without OpenVMS?
          Yes, with the DCL interpreter (Chapter 7).

      Does it scale?
          Across a VMScluster, in theory.  One process at a time, in
          practice.

      Where are the arrays?
          There are none.  We have made our peace with this.

      Why is every request so slow?
          Each one creates a process, which is what processes are for.

      Is there a dark mode?
          Your terminal is the dark mode.

      Can I contribute in Fortran?
          Not yet.


  ____________________________________________________________________________

  17  CONTRIBUTING

      Patches are welcome as pull requests or as BACKUP savesets.  Follow
      Chapter 14, run the tests (Chapter 10), and keep lines under 80
      columns: some of us still use VT220s, and all of us use them in
      spirit.  A new Artisan command is a procedure in
      [.FRAMEWORK.ILLUMINATE.CONSOLE.COMMANDS] named after the command
      (MAKE:MODEL is MAKE_MODEL.COM).

      Laravel for DCL belongs with the other ports in the Laravel for
      Laravel Ports index (https://github.com/pihedy/laravel-for-laravel-
      ports).  Its strategic justification: VMS has had a scripting
      language, a process model and a record database since 1978, and a
      TCP/IP stack for anyone who bought the license; the web framework was
      simply late.


  ____________________________________________________________________________

  18  REMOVING THE PRODUCT

      $ @SYS$STARTUP:LARAVEL$SHUTDOWN
      $ PRODUCT REMOVE LARAVEL

      Remove the lines added to SYSTARTUP_VMS.COM and SYLOGIN.COM, and any
      services made with LARAVEL$SERVICE (REMOVE name).  Your applications
      are yours to keep.  We understand if you do not.


  ____________________________________________________________________________

  19  KIT CONTENTS

      AAAREADME.TXT    This manual.
      LICENSE.TXT      The MIT License.
      LARAVEL.COM      The installer (LARAVEL NEW).
      [.FRAMEWORK]     The framework ("Illuminate"), stubs and error views.
      [.SKELETON]      The application that LARAVEL NEW copies.
      [.TESTS]         The framework's tests, and RUN_TESTS.COM.
      [.KIT]           LARAVEL$STARTUP, LARAVEL$SHUTDOWN, LARAVEL$SYMBOLS,
                       LARAVEL$SERVICE, LARAVEL$IVP, INSTALL, BUILD_KIT,
                       COPY_TREE and DELETE_TREE.

      To rebuild the kits on OpenVMS: @[.KIT]BUILD_KIT  (makes [.DIST]).


  ____________________________________________________________________________

  20  RELEASE NOTES FOR VERSION 0.0-1

      o  First release.  The version is ZeroVer, and will stay that way.
      o  Strings are limited by DCL: a request line or header longer than
         32,767 bytes, or a symbol longer than 8,191 bytes (32,767 on V8.4
         and later), is cut short.  So is any request body that is.
      o  WHERE and ALL read a table from start to end; keep tables small.
      o  Each request creates a process: expect requests per minute, not
         per second.  This is a feature.
      o  Under the DCL interpreter, a URL-encoded UTF-8 character arrives
         as two Latin-1 characters.
      o  ARTISAN MAKE: names keep Laravel's case (PostController.com) only
         where SET PROCESS/PARSE_STYLE=EXTENDED keeps case; elsewhere they
         are folded, which DCL never minds.


  ____________________________________________________________________________

  21  LICENSE

      MIT.  See LICENSE.TXT.  Take it; it has been waiting since 1978.

      Laravel is a trademark of Taylor Otwell.  OpenVMS is a trademark of
      its owners.  This project is affiliated with neither, and both have
      been spared knowing about it.


                         Laravel for DCL.
                         Uptime measured in years.
                         Throughput measured in minutes.
