library(showtext)

test_showtext_end = function()
{
    devs = get(".pkg.env", asNamespace("showtext"))$.devs
    initial_devices = ls(devs, all.names = TRUE)
    gc_calls = new.env()
    gc_calls$n = 0L
    assign(".showtext_test_gc_calls", gc_calls, envir = .GlobalEnv)
    trace("gc", where = baseenv(), print = FALSE,
          tracer = quote(.showtext_test_gc_calls$n <-
                         .showtext_test_gc_calls$n + 1L))
    on.exit({
        untrace("gc", where = baseenv())
        rm(".showtext_test_gc_calls", envir = .GlobalEnv)
    }, add = TRUE)

    finalized = new.env()
    finalized$first = 0L
    finalized$second = 0L
    add_marker = function(id, name)
    {
        marker = new.env()
        reg.finalizer(marker, function(e) finalized[[name]] <-
                          finalized[[name]] + 1L)
        devs[[id]]$marker = marker
        rm(marker)
    }
    new_device = function()
    {
        pdf(NULL)
        id = dev.cur()
        plot.new()
        width = strwidth("Device restoration")
        list(id = id, width = width)
    }
    stopifnot(length(initial_devices) == 0L)
    first = new_device()
    on.exit(dev.off(first$id), add = TRUE)
    showtext_begin()
    text(0.5, 0.5, "First device")
    first_key = setdiff(ls(devs, all.names = TRUE), initial_devices)
    stopifnot(length(first_key) == 1L)
    add_marker(first_key, "first")

    second = new_device()
    on.exit(dev.off(second$id), add = TRUE)
    showtext_begin()
    text(0.5, 0.5, "Second device")
    second_key = setdiff(ls(devs, all.names = TRUE), c(initial_devices, first_key))
    stopifnot(length(second_key) == 1L)
    add_marker(second_key, "second")

    for(value in list(NA, TRUE + 0, logical(), c(TRUE, FALSE), NULL, "FALSE")) {
        err = tryCatch(showtext_end(gc = value), error = identity)
        stopifnot(inherits(err, "error"),
                  grepl("single non-missing logical", conditionMessage(err)),
                  setequal(ls(devs, all.names = TRUE), c(first_key, second_key)))
    }

    calls = gc_calls$n
    stopifnot(is.null(showtext_end(gc = FALSE)), gc_calls$n == calls,
              setequal(ls(devs, all.names = TRUE), first_key),
              identical(strwidth("Device restoration"), second$width))
    text(0.5, 0.4, "Restored second device")
    base::gc()
    stopifnot(finalized$second == 1L, finalized$first == 0L)

    dev.set(first$id)
    text(0.5, 0.3, "Still using showtext")
    calls = gc_calls$n
    stopifnot(is.null(showtext_end()), gc_calls$n == calls + 1L,
              length(ls(devs, all.names = TRUE)) == 0L,
              identical(strwidth("Device restoration"), first$width),
              finalized$first == 1L)
    text(0.5, 0.4, "Restored first device")

    for(i in 1:5) {
        showtext_begin()
        showtext_begin()
        calls = gc_calls$n
        showtext_end(gc = FALSE)
        stopifnot(gc_calls$n == calls, length(ls(devs, all.names = TRUE)) == 0L,
                  identical(strwidth("Device restoration"), first$width))
    }

    showtext_begin()
    calls = gc_calls$n
    suppressMessages(showtext.end(gc = FALSE))
    stopifnot(gc_calls$n == calls, length(ls(devs, all.names = TRUE)) == 0L)
    showtext_begin()
    calls = gc_calls$n
    suppressMessages(showtext.end())
    stopifnot(gc_calls$n == calls + 1L, length(ls(devs, all.names = TRUE)) == 0L)
    showtext_begin()
    calls = gc_calls$n
    showtext_end(gc = TRUE)
    stopifnot(gc_calls$n == calls + 1L, length(ls(devs, all.names = TRUE)) == 0L)
    err = tryCatch(showtext_end(gc = FALSE), error = identity)
    stopifnot(inherits(err, "error"),
              grepl("current device did not turn on showtext", conditionMessage(err)))
}

test_showtext_end()

test_reopen_device = function()
{
    pdf(NULL)
    on.exit(dev.off())
    plot.new()
    width = strwidth("Reopened device")
    showtext_begin()
    text(0.5, 0.5, "Using showtext")
    showtext_end(gc = FALSE)
    stopifnot(identical(strwidth("Reopened device"), width))
    text(0.5, 0.4, "Restored device")
}
for(i in 1:5) test_reopen_device()
base::gc()
err = tryCatch(showtext_end(gc = FALSE), error = identity)
stopifnot(inherits(err, "error"),
          grepl("no active graphics device", conditionMessage(err)))
