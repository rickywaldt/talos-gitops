# Restore etcd from a backup

<!-- OUTLINE. Do the exercise first, then replace every question with your own text and
     remove these comments. Use upgrade-talos.md as the example. Aim for one page. -->

One sentence: what is lost, and what does this runbook bring back?

| | |
| --- | --- |
| **When** | <!-- When do you need this, and when not? One failed node is NOT a reason: why? --> |
| **Duration** | <!-- Measure it: from the first command until the smoke test passes. --> |
| **Impact** | <!-- What does not work in the meantime? What is lost for good? --> |
| **Last practised** | <!-- Date, and how old the backup was. --> |

## Before you start

<!-- 1. How do you see that etcd is really gone? (talosctl etcd members, talosctl service etcd)
     2. Which backup do you use, and how do you check that it is not empty? (~/etcd-backups)
     3. Which other file do you need, and why is a backup useless without it? See ADR 0010.
     4. If one node still has good data: what could you save first? -->

## Restore

<!-- Prepare the exercise. These two lines prove later what came back and what did not:

       kubectl -n demo create configmap before-backup --from-literal=x=1
       ./ops/backup-etcd.sh
       kubectl -n demo create configmap after-backup --from-literal=x=1

     Commands you need, in this order. Explain each step in your own words.

     1. Wipe the data of all three nodes:

       talosctl -n 172.16.0.11,172.16.0.12,172.16.0.13 reset --graceful=false --reboot \
         --system-labels-to-wipe=EPHEMERAL --wait=false

     2. Check the state of etcd on EVERY node. It has to be "Preparing" three times.

       talosctl -n 172.16.0.11 service etcd | grep STATE

        In my test, one node said "Running". What had happened, and what do you do then?

     3. Restore on ONE node. Why not on all three?

       talosctl -n 172.16.0.11 bootstrap --recover-from=<file>

     4. Watch the other two join: kubectl get nodes --watch -->

## Check

<!-- 1. Which of the two configmaps is there, and what does that tell you?
     2. Are the CA and the passwords still the same? Why does that matter?
     3. Prometheus and Loki will crash. Look at their logs: why? What fixes it, and what does
        that cost? (kubectl -n monitoring get pvc)
     4. ./ops/smoke-test.sh -->

## When it goes wrong

<!-- What did YOU run into? Write down the message you saw and what helped. -->

## Notes from the last time

<!-- Times, surprises, and what you would do differently. -->
