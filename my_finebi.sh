#/bin/bash

FINEBI_HOME=/opt/module/FineBI

if [[ -z $1 ]]
then 
	echo "NO ARGS ERROR! USAGE: {my_finebi.sh start | stop | status}"
	exit
fi

count=0

get_status(){
	count=`ps -ef | grep finebi | grep -v grep | wc -l`
}

case $1 in
start)
	get_status
	if [[ $count -eq 1 ]]
	then 
		echo "FineBI 已在运行~"
		exit;
	elif [[ $count -gt 1 ]]
	then 
		echo "FineBI 进程数大于1，异常，请排查！！！"
		exit;
	fi
	nohup $FINEBI_HOME/bin/finebi >/dev/null 2>&1 &
	;;
stop)
	get_status
	if [[ $count -eq 0 ]]
	then 
		echo "FineBI 未在运行~"
		exit;
	fi
	ps -ef | grep finebi | grep -v grep | awk '{print $2}' | xargs -n1 kill -9
	;;
status)
	get_status
	if [[ $count -eq 0 ]]
	then 
		echo "FineBI 未在运行~"
	elif [[ $count -eq 1 ]]
	then 
		echo "FineBI 已在运行~"
	elif [[ $count -gt 1 ]]
	then 
		echo "FineBI 进程数大于1，异常，请排查！！！"
	fi
	;;
*)
	echo "ILLEGAL ARGS ERROR! USAGE: {my_finebi.sh start | stop | status}"
	;;
esac

