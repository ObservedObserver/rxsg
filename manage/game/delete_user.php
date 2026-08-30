<?php
	//删除玩家（删号：删除登录密码禁止再登录，标记删号状态，踢下线）
	//参数列表：
	//uid:玩家UID
	//返回
	//array[]:删除结果
	if (!defined("MANAGE_INTERFACE")) exit;

	$uid = isset($uid) ? intval($uid) : 0;
	if ($uid <= 1000) exit("uid_invalid");
	$user = sql_fetch_one("select uid,passport,name,state from sys_user where uid='$uid'");
	if (empty($user)) exit("玩家不存在");

	//踢下线（session 文件真实路径 /var/www/html/server/game/sessions/）
	file_put_contents("/var/www/html/server/game/sessions/$uid", "0");
	//删除登录密码，禁止再登录
	sql_query("delete from test_passport where passport='".$user['passport']."'");
	//标记删号状态
	sql_query("update sys_user set state=4 where uid='$uid'");
	//清理在线状态
	sql_query("delete from sys_sessions where uid='$uid'");
	sql_query("delete from sys_online where uid='$uid'");
	sql_query("delete from sys_user_comming where uid='$uid'");

	$ret[] = "玩家 ".$user['name']."(".$user['passport'].") 已删除（删号处理，无法再登录）";
?>