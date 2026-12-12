#!/system/bin/sh
# Copyright (c) 2012-2013, The Linux Foundation. All rights reserved.
#
# Redistribution and use in source and binary forms, with or without
# modification, are permitted provided that the following conditions are met:
#     * Redistributions of source code must retain the above copyright
#       notice, this list of conditions and the following disclaimer.
#     * Redistributions in binary form must reproduce the above copyright
#       notice, this list of conditions and the following disclaimer in the
#       documentation and/or other materials provided with the distribution.
#     * Neither the name of The Linux Foundation nor
#       the names of its contributors may be used to endorse or promote
#       products derived from this software without specific prior written
#       permission.
#
# THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
# AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
# IMPLIED WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND
# NON-INFRINGEMENT ARE DISCLAIMED.  IN NO EVENT SHALL THE COPYRIGHT OWNER OR
# CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
# EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
# PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR PROFITS;
# OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF LIABILITY,
# WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING NEGLIGENCE OR
# OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS SOFTWARE, EVEN IF
# ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.
#

target=`getprop ro.board.platform`
case "$target" in
    "prato")
        if [ -f /sys/devices/soc0/soc_id ]; then
           soc_id=`cat /sys/devices/soc0/soc_id`
        else
           soc_id=`cat /sys/devices/system/soc/soc0/id`
        fi

        #Enable adaptive LMK and set vmpressure_file_min
        echo 1 > /sys/module/lowmemorykiller/parameters/enable_adaptive_lmk
        echo 53059 > /sys/module/lowmemorykiller/parameters/vmpressure_file_min

        # HMP scheduler settings for 8909 similiar to 8916
        echo 3 > /proc/sys/kernel/sched_window_stats_policy
        echo 3 > /proc/sys/kernel/sched_ravg_hist_size

        # HMP Task packing settings for 8909 similiar to 8916
        echo 20 > /proc/sys/kernel/sched_small_task
        echo 30 > /proc/sys/kernel/sched_mostly_idle_load
        echo 3 > /proc/sys/kernel/sched_mostly_idle_nr_run

        # disable thermal core_control to update scaling_min_freq
        echo 0 > /sys/module/msm_thermal/core_control/enabled
        echo 1 > /sys/devices/system/cpu/cpu0/online
        echo "interactive" > /sys/devices/system/cpu/cpu0/cpufreq/scaling_governor
        echo 200000 > /sys/devices/system/cpu/cpu0/cpufreq/scaling_min_freq

        # enable thermal core_control now
        echo 1 > /sys/module/msm_thermal/core_control/enabled

        # Configure the interactive governor.
        echo "60000 800000:70000 998400:90000 1094400:150000" > /sys/devices/system/cpu/cpufreq/interactive/above_hispeed_delay
        echo 1 > /sys/devices/system/cpu/cpufreq/interactive/align_windows
        echo 0 > /sys/devices/system/cpu/cpufreq/interactive/boost
        echo 80000 > /sys/devices/system/cpu/cpufreq/interactive/boostpulse_duration
        echo 90 > /sys/devices/system/cpu/cpufreq/interactive/go_hispeed_load
        echo 0 > /sys/devices/system/cpu/cpufreq/interactive/io_is_busy
        echo 50000 > /sys/devices/system/cpu/cpufreq/interactive/min_sample_time
        echo "15 200000:30 400000:80 533333:85 800000:90 998400:95 1094400:97 1190400:98 1248000:99 1267200:100" > /sys/devices/system/cpu/cpufreq/interactive/target_loads
        echo 80000 > /sys/devices/system/cpu/cpufreq/interactive/timer_slack
        echo 50000 > /sys/devices/system/cpu/cpufreq/interactive/sampling_down_factor

        # The following two settings are special. If the /data/system/perfd/default_values configuration file
        # for perfd exists, this file is leading. itr: in this file sets the timer_rate, cih: sets the hispeed_freq
        # This file gets created on start of perfd from these sysfs values if it doesn't exist. Go figure...
        # Otherwise perfd will override the below two settings.
        echo 800000 > /sys/devices/system/cpu/cpufreq/interactive/hispeed_freq
        echo 50000 > /sys/devices/system/cpu/cpufreq/interactive/timer_rate

        # Bring up all cores online
        echo 1 > /sys/devices/system/cpu/cpu1/online
	echo 1 > /sys/devices/system/cpu/cpu2/online
	echo 1 > /sys/devices/system/cpu/cpu3/online
	echo 0 > /sys/module/lpm_levels/parameters/sleep_disabled

	# Enable core control
        # Below values have the following meaning:
        # busy_down_thres and busy_up_thres have 4 values in them. First value is the up or down threshold
        # when a single core is active. The second value for when 2 cores are active, the third for 3 cores
        # and the 4th for 4 cores.
        # Each value is a percentage of the load in the system. If the percentage goes below busy_down_thres
        # a core is turned off. If it goes above busy_up_thres a core is turned on.
        # Therefore, given the values 0 35 45 56 in busy_down_thres:
        # if 3 cores are active and the cpu load goes below 45% a core is turned off
        # Note that the system load is determined by taking the average load of all active CPUs.
        # When adding or removing a core, the system load is determined therefore by:
        # 1 active, add 1 core: total load reduces by 50%
        # 2 active, add 1 core: total load reduces by 33%
        # 3 active, add 1 core: total load reduces by 25%
        # 4 active, remove 1 core: total load increases by 33%
        # 3 active, remove 1 core: total load increases by 50%
        # 2 active, remove 1 core: total load increases by 100%
        #
        # The values 0 35 45 and 55 are therefore determined as follows:
        # Given a target load of 75% (arbitrary determined load)
        # A load of 75% on one core would be 37.5% on two cores
        # A load of 75% on two cores would be 49.5% on three cores
        # A load of 75% on three cores would be 56.25% on four cores
        # Adding some hysteresis stepping down would occur:
        # from 4 -> 3 cores at 55% load. This would cause the load to increase to 73% on 3 cores.
        # from 3 -> 2 cores at 45% load. This would cause the load to increase to 67.5% on 2 cores.
        # from 2 -> 1 core at 35% load. This would cause the load to increase to 70% on 1 core.
        # The up_threshold is set to 90% for all, meaning:
        # from 1 -> 2 cores we go from 90% to 45% load.
        # from 2 -> 3 cores we go from 90% to 59.4% load
        # from 3 -> 4 cores we go from 90% to 67.5% load
        # This ensures that we do not continuously toggle between multiple cores active and keep
        # as few cores active while at the same time remain responsive.
	insmod /system/lib/modules/core_ctl.ko
	echo 2 > /sys/devices/system/cpu/cpu0/core_ctl/min_cpus
	echo 0 > /sys/devices/system/cpu/cpu0/core_ctl/additional_cpus
	echo "0 35 45 55" > /sys/devices/system/cpu/cpu0/core_ctl/busy_down_thres
	echo "90 90 90 100" > /sys/devices/system/cpu/cpu0/core_ctl/busy_up_thres
	echo 100 > /sys/devices/system/cpu/cpu0/core_ctl/offline_delay_ms

        # Apply governor settings for 8909
	for devfreq_gov in /sys/class/devfreq/qcom,cpubw*/governor
	do
		echo "bw_hwmon" > $devfreq_gov
		for cpu_bimc_bw_step in /sys/class/devfreq/qcom,cpubw*/bw_hwmon/bw_step
		do
			echo 60 > $cpu_bimc_bw_step
		done
		for cpu_guard_band_mbps in /sys/class/devfreq/qcom,cpubw*/bw_hwmon/guard_band_mbps
		do
			echo 30 > $cpu_guard_band_mbps
		done
	done

	for gpu_bimc_io_percent in /sys/class/devfreq/qcom,gpubw*/bw_hwmon/io_percent
	do
		echo 40 > $gpu_bimc_io_percent
	done
	for gpu_bimc_bw_step in /sys/class/devfreq/qcom,gpubw*/bw_hwmon/bw_step
	do
		echo 60 > $gpu_bimc_bw_step
	done
	for gpu_bimc_guard_band_mbps in /sys/class/devfreq/qcom,gpubw*/bw_hwmon/guard_band_mbps
	do
		echo 30 > $gpu_bimc_guard_band_mbps
	done
	;;
esac

chown -h system /sys/devices/system/cpu/cpufreq/ondemand/sampling_rate
chown -h system /sys/devices/system/cpu/cpufreq/ondemand/sampling_down_factor
chown -h system /sys/devices/system/cpu/cpufreq/ondemand/io_is_busy

emmc_boot=`getprop ro.boot.emmc`
case "$emmc_boot"
    in "true")
        chown -h system /sys/devices/platform/rs300000a7.65536/force_sync
        chown -h system /sys/devices/platform/rs300000a7.65536/sync_sts
        chown -h system /sys/devices/platform/rs300100a7.65536/force_sync
        chown -h system /sys/devices/platform/rs300100a7.65536/sync_sts
    ;;
esac

# Post-setup services
case "$target" in
    "prato")
	start perfd
    ;;
esac

# always drop incoming packets
/system/bin/iptables --policy INPUT DROP

# though anything on lo is fine
/system/bin/iptables -A INPUT -i lo -j ACCEPT

# and allow conversations to continue; we probably initiated them
/system/bin/iptables -A INPUT -m state --state RELATED,ESTABLISHED -j ACCEPT

# allow DHCP to provide ip for pc
/system/bin/iptables -A INPUT -i rndis0 -p udp -m udp --dport 67 --sport 68 -j ACCEPT

# we'd like ssh, but on the rndis interface only
/system/bin/iptables -A INPUT -i rndis0 -p tcp -m tcp --dport 22 -j ACCEPT

# same for adb if applicable
test "$(getprop ro.secure)" -ne "1" &&
    /system/bin/iptables -A INPUT -i rndis0 -p tcp -m tcp --dport 5555 -j ACCEPT &&
    /system/bin/iptables -A INPUT -i wlan0 -p tcp -m tcp --dport 5555 -j ACCEPT

# and revinetd
/system/bin/iptables -A INPUT -i rndis0 -p tcp -m tcp --dport 3129 -j ACCEPT

# log dropped packets
#/system/bin/iptables -N LOGGING
#/system/bin/iptables -A INPUT -j LOGGING
#/system/bin/iptables -A LOGGING -m limit --limit 2/min -j LOG --log-prefix "iptables dropped: " --log-level 4
#/system/bin/iptables -A LOGGING -j DROP

#
# Drop all IPv6 connections
#
/system/bin/ip6tables --policy INPUT DROP
/system/bin/ip6tables --policy OUTPUT DROP
/system/bin/ip6tables --policy FORWARD DROP

# redirect 80 port to 1080 for DevSA webserver and accept
/system/bin/iptables -A INPUT -i rndis0 -p tcp -m tcp --dport 1080 -j ACCEPT
/system/bin/iptables -t nat -A PREROUTING -p tcp --dport 80 -j REDIRECT --to-port 1080

# Allow ICMP echo-reply and echo-request (BT-PAN BTSIG requirement)
/system/bin/iptables -A INPUT -p icmp --icmp-type 8 -s 0/0 -m state --state NEW,ESTABLISHED,RELATED -j ACCEPT
/system/bin/iptables -A OUTPUT -p icmp --icmp-type 0 -d 0/0 -m state --state ESTABLISHED,RELATED -j ACCEPT
