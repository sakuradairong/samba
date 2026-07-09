/*
 * Unix SMB/CIFS implementation.
 *
 * Unit tests for util_pw.c
 *
 * Copyright (C) 2026
 *
 * This program is free software; you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation; either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program.  If not, see <http://www.gnu.org/licenses/>.
 */

#include <stdarg.h>
#include <stddef.h>
#include <stdint.h>
#include <setjmp.h>
#include <cmocka.h>

#include "lib/replace/replace.h"
#include "system/passwd.h"
#include <talloc.h>

#include "lib/util/util_pw.h"

static int setup(void **state)
{
	TALLOC_CTX *mem_ctx = talloc_new(NULL);

	assert_non_null(mem_ctx);
	*state = mem_ctx;

	return 0;
}

static int teardown(void **state)
{
	TALLOC_CTX *mem_ctx = *state;
	TALLOC_FREE(mem_ctx);

	return 0;
}

static void test_tcopy_passwd_preserves_null_optional_fields(void **state)
{
	TALLOC_CTX *mem_ctx = *state;
	struct passwd from = {
		.pw_name = discard_const_p(char, "root"),
		.pw_passwd = NULL,
		.pw_uid = 0,
		.pw_gid = 0,
		.pw_gecos = NULL,
		.pw_dir = discard_const_p(char, "/"),
		.pw_shell = discard_const_p(char, "/bin/sh"),
	};
	struct passwd *copy = NULL;

	copy = tcopy_passwd(mem_ctx, &from);
	assert_non_null(copy);

	assert_non_null(copy->pw_name);
	assert_string_equal(copy->pw_name, "root");
	assert_null(copy->pw_passwd);
	assert_int_equal(copy->pw_uid, 0);
	assert_int_equal(copy->pw_gid, 0);
	assert_null(copy->pw_gecos);
	assert_non_null(copy->pw_dir);
	assert_string_equal(copy->pw_dir, "/");
	assert_non_null(copy->pw_shell);
	assert_string_equal(copy->pw_shell, "/bin/sh");
}

int main(int argc, char *argv[])
{
	int rc;
	const struct CMUnitTest tests[] = {
		cmocka_unit_test(test_tcopy_passwd_preserves_null_optional_fields),
	};

	if (argc == 2) {
		cmocka_set_test_filter(argv[1]);
	}
	cmocka_set_message_output(CM_OUTPUT_SUBUNIT);

	rc = cmocka_run_group_tests(tests, setup, teardown);

	return rc;
}
