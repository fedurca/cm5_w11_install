from pathlib import Path

path = Path("/usr/local/src/xrdp-nla/xrdp/xrdp_wm.c")
text = path.read_text()
if "NLA autologin skips the login window" in text:
    print("already_patched")
    raise SystemExit(0)

old = '''                    else if (g_strncasecmp("username", q, 255) == 0)
                    {
                        /* if the username has been asked for by the module, use what the
                           client says.
                           if the username has been manually set in the config, use that
                           instead of what the client says. */
                        if (g_strncmp("ask", r, 3) == 0)
                        {
                            r = self->session->client_info->username;
                        }
                    }
'''
new = '''                    else if (g_strncasecmp("username", q, 255) == 0)
                    {
                        /* if the username has been asked for by the module, use what the
                           client says.
                           if the username has been manually set in the config, use that
                           instead of what the client says. */
                        if (g_strncmp("ask", r, 3) == 0)
                        {
                            r = self->session->client_info->username;
                        }
                    }
                    else if (g_strncasecmp("pampassword", q, 255) == 0)
                    {
                        /* NLA autologin skips the login window, so ask-style PAM
                           passwords must be taken from the client credentials. */
                        if (g_strncmp("ask", r, 3) == 0)
                        {
                            r = self->session->client_info->password;
                        }
                    }
                    else if (g_strncasecmp("pamusername", q, 255) == 0)
                    {
                        if (g_strncmp("ask", r, 3) == 0)
                        {
                            r = self->session->client_info->username;
                        }
                    }
'''
if old not in text:
    raise SystemExit("pattern_not_found")
path.write_text(text.replace(old, new, 1))
print("patched")
