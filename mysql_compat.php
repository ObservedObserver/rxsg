<?php
/**
 * mysql_* -> mysqli_* compatibility shim
 * Lets legacy admin/user code (manage/, user/, BandServer/) run on PHP 7.
 * Loaded automatically via auto_prepend_file (see docker/php-shim.ini).
 */

// Route all PHP error_log() output into a single place (agents/log/),
// instead of scattering to /tmp or the container's stderr.
if (!ini_get('error_log')) {
    @ini_set('error_log', __DIR__ . '/agents/log/php_error.log');
}

if (!function_exists('mysql_connect')) {

    $GLOBALS['__mysql_compat_default_link'] = null;

    function __mysql_compat_link($link = null)
    {
        if ($link !== null) {
            return $link;
        }
        if (isset($GLOBALS['__mysql_compat_default_link']) && $GLOBALS['__mysql_compat_default_link'] !== null) {
            return $GLOBALS['__mysql_compat_default_link'];
        }
        return null;
    }

    function __mysql_compat_parse_host($host)
    {
        $port = 3306;
        if ($host !== null && strpos($host, ':') !== false) {
            $parts = explode(':', $host, 2);
            $host = $parts[0];
            if (isset($parts[1]) && $parts[1] !== '') {
                $port = (int) $parts[1];
            }
        }
        return array($host, $port);
    }

    function mysql_connect($host = null, $user = null, $pass = null, $new_link = false, $client_flags = 0)
    {
        list($host, $port) = __mysql_compat_parse_host($host);
        $link = @mysqli_connect($host, $user, $pass, null, $port);
        if (!$link) {
            return false;
        }
        @mysqli_set_charset($link, 'utf8');
        $GLOBALS['__mysql_compat_default_link'] = $link;
        return $link;
    }

    function mysql_pconnect($host = null, $user = null, $pass = null, $client_flags = 0)
    {
        return mysql_connect($host, $user, $pass);
    }

    function mysql_select_db($dbname, $link = null)
    {
        $link = __mysql_compat_link($link);
        if (!$link) {
            return false;
        }
        return mysqli_select_db($link, $dbname);
    }

    function mysql_query($sql, $link = null)
    {
        $link = __mysql_compat_link($link);
        if (!$link) {
            return false;
        }
        return mysqli_query($link, $sql);
    }

    function mysql_error($link = null)
    {
        $link = __mysql_compat_link($link);
        return $link ? mysqli_error($link) : mysqli_connect_error();
    }

    function mysql_errno($link = null)
    {
        $link = __mysql_compat_link($link);
        return $link ? mysqli_errno($link) : mysqli_connect_errno();
    }

    function mysql_insert_id($link = null)
    {
        $link = __mysql_compat_link($link);
        return $link ? mysqli_insert_id($link) : 0;
    }

    function mysql_affected_rows($link = null)
    {
        $link = __mysql_compat_link($link);
        return $link ? mysqli_affected_rows($link) : -1;
    }

    function mysql_num_rows($result)
    {
        return mysqli_num_rows($result);
    }

    function mysql_num_fields($result)
    {
        return mysqli_num_fields($result);
    }

    function mysql_fetch_array($result, $result_type = MYSQLI_BOTH)
    {
        return mysqli_fetch_array($result, $result_type);
    }

    function mysql_fetch_assoc($result)
    {
        return mysqli_fetch_assoc($result);
    }

    function mysql_fetch_row($result)
    {
        return mysqli_fetch_row($result);
    }

    function mysql_fetch_object($result, $class_name = 'stdClass', $params = null)
    {
        if ($class_name !== 'stdClass' && !empty($params)) {
            return mysqli_fetch_object($result, $class_name, $params);
        }
        return mysqli_fetch_object($result, $class_name);
    }

    function mysql_free_result($result)
    {
        return mysqli_free_result($result);
    }

    function mysql_data_seek($result, $offset)
    {
        return mysqli_data_seek($result, $offset);
    }

    function mysql_real_escape_string($unescaped_string, $link = null)
    {
        $link = __mysql_compat_link($link);
        if ($link) {
            return mysqli_real_escape_string($link, $unescaped_string);
        }
        return addslashes($unescaped_string);
    }

    function mysql_close($link = null)
    {
        $link = __mysql_compat_link($link);
        if ($link) {
            @mysqli_close($link);
        }
        $GLOBALS['__mysql_compat_default_link'] = null;
        return true;
    }

    function mysql_result($result, $row, $field = 0)
    {
        mysqli_data_seek($result, $row);
        $r = mysqli_fetch_array($result);
        if ($r === null || $r === false) {
            return false;
        }
        if (is_string($field)) {
            return isset($r[$field]) ? $r[$field] : false;
        }
        $keys = array_keys($r);
        return isset($keys[$field]) ? $r[$keys[$field]] : false;
    }

    if (!defined('MYSQL_ASSOC')) {
        define('MYSQL_ASSOC', MYSQLI_ASSOC);
        define('MYSQL_NUM', MYSQLI_NUM);
        define('MYSQL_BOTH', MYSQLI_BOTH);
    }
}

/*
 * PHP 7 compatibility shims for functions removed in PHP 7.0.
 * The legacy codebase uses POSIX regex (ereg/eregi/split) and
 * magic_quotes_runtime; these are re-implemented on top of preg_*.
 */

if (!function_exists('eregi')) {
    function eregi($pattern, $string, &$matches = null)
    {
        if ($matches !== null) {
            return preg_match('/' . $pattern . '/i', $string, $matches);
        }
        return preg_match('/' . $pattern . '/i', $string);
    }
}

if (!function_exists('ereg')) {
    function ereg($pattern, $string, &$matches = null)
    {
        if ($matches !== null) {
            return preg_match('/' . $pattern . '/', $string, $matches);
        }
        return preg_match('/' . $pattern . '/', $string);
    }
}

if (!function_exists('eregi_replace')) {
    function eregi_replace($pattern, $replacement, $string)
    {
        return preg_replace('/' . $pattern . '/i', $replacement, $string);
    }
}

if (!function_exists('ereg_replace')) {
    function ereg_replace($pattern, $replacement, $string)
    {
        return preg_replace('/' . $pattern . '/', $replacement, $string);
    }
}

if (!function_exists('split')) {
    function split($pattern, $string, $limit = -1)
    {
        if ($limit > 0) {
            return preg_split('/' . $pattern . '/', $string, $limit);
        }
        return preg_split('/' . $pattern . '/', $string);
    }
}

if (!function_exists('spliti')) {
    function spliti($pattern, $string, $limit = -1)
    {
        if ($limit > 0) {
            return preg_split('/' . $pattern . '/i', $string, $limit);
        }
        return preg_split('/' . $pattern . '/i', $string);
    }
}

if (!function_exists('set_magic_quotes_runtime')) {
    function set_magic_quotes_runtime($new_setting)
    {
        return false;
    }
}

// Read a field from a Flex message that may be either an object or an
// associative array (Ruffle encodes Flex AMF3 messages as AMF0 arrays).
if (!function_exists('amf_msg_get')) {
    function amf_msg_get($msg, $key)
    {
        if (is_object($msg)) {
            return isset($msg->$key) ? $msg->$key : null;
        }
        if (is_array($msg)) {
            return array_key_exists($key, $msg) ? $msg[$key] : null;
        }
        return null;
    }
}

if (!function_exists('get_magic_quotes_runtime')) {
    function get_magic_quotes_runtime()
    {
        return 0;
    }
}

