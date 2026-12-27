# Replace a node

<!-- OUTLINE. Do the exercise first, then replace every question with your own text and
     remove these comments. Use upgrade-talos.md as the example. Aim for one page. -->

One sentence: a machine is broken for good, and a new, empty one takes its place.

| | |
| --- | --- |
| **When** | <!-- When do you replace a node, and when do you just wait or restart it? --> |
| **Duration** | <!-- Measure it. --> |
| **Impact** | <!-- What do users notice? Watch the website during the exercise. --> |
| **Last practised** | |

## Before you start

<!-- 1. How many nodes are healthy? What happens to etcd if a second one fails now?
     2. Is there a fresh backup?
     3. What do you have to know about the new machine? (address, empty disk) -->

## Replace

<!-- Simulate a new machine by wiping node-02 completely, without warning:

       talosctl -n 172.16.0.12 reset --graceful=false --reboot --wait=false

     Wait a minute. How can you see that it is empty and waits for a configuration?
     (Look at the node-02 tab in the playground.)

     1. etcd still counts the old machine. Remove it. Why is that necessary?

       talosctl -n 172.16.0.11 etcd members
       talosctl -n 172.16.0.11 etcd remove-member <ID of node-02>

     2. Kubernetes still knows the old node too:

       kubectl delete node node-02

     3. Let Terraform set up the new machine. Look at the plan first: what should it say?

       terraform -chdir=terraform/cluster plan -replace=talos_machine.node_02
       terraform -chdir=terraform/cluster apply -replace=talos_machine.node_02 -->

## Check

<!-- 1. kubectl get nodes: what do you see in the AGE column?
     2. talosctl etcd members: three members again? Is one still a LEARNER? What is that?
     3. One Prometheus may crash on the new node. Why only that one? Which volume do you have
        to delete, and why does it not come back by itself?
     4. ./ops/smoke-test.sh -->

## When it goes wrong

<!-- What did YOU run into? -->

## Notes from the last time

<!-- Times, surprises, and what you would do differently. -->
