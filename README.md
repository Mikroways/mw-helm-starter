# Mikroways helm charts starter: mw-helm-starter
![Helm Test Status](https://github.com/Mikroways/mw-helm-starter/actions/workflows/helm-chart-linter.yaml/badge.svg)

The main goal to this repository is to have a library of helm scaffoldings to use
with the `helm create` command in order to:

- Automatize chart creation with some of the
  [helm best practices](https://helm.sh/docs/chart_best_practices/) and
  [helm tips and tricks](https://helm.sh/docs/howto/charts_tips_and_tricks/)
- Act as a baseline to chart development flow.

## How to use it

### Using helm starter plugin

Ensure you have [helm starter plugin](https://github.com/salesforce/helm-starter/tree/master).
Then, run:

```sh
helm starter fetch https://github.com/Mikroways/mw-helm-starter.git
```
> You can update starter using: `helm starter update mw-helm-starter`.

Then simply run:

```sh
helm create testing-starter -p mw-helm-starter/single-container
```

Also you can update your starter using:

```
helm starter update mw-helm-starter
```

### Install using git only

Clone this repository where you want, and pass along the scaffold path to the
`helm create` command:

```sh
# Clone the repo
git clone  https://github.com/Mikroways/mw-helm-starter.git /tmp/mw-helm-starter
# Create the chart for a single image case
helm create testing-starter -p /tmp/mw-helm-starter/single-container
```

## Provided starters

### Single container

[`single-containet`](./single-container) creates a chartm, similar to the one
created by `helm create`, but adds some convenient configuration for
managing container environment variables and persistence:

* `env`: define environment variables using a dictionary.
* `config.env`: defines environment variables to be set using a configmap
* `config.secretEnv`: defines environment variables using a secret. This
  separation from `config.env` allows an independent management of secrets using
  tools like helm secret.
* `persistence`: add support for creating and mounting volumes.
* `extraVolumes` and `extraVolumeMounts`: add other volumes, for example an
  `emptyDir` for a path that the application must write outside `/tmp`.


### Multiple containers
[`multiple-containers`](./multiple-containers) extends `single-container` with multiple containers that can define same configuration but under a container name key. It also adds:

* `jobs`: add same logic for main chart but for specific jobs. It allows to define diferent jobs using a dictionary where key will be used as job name. It also can be used to specify custom annotations to be used for example as helm hooks / argo waves.
* `cronjobs`: same as jobs.
* `extraDeployments`: same as jobs.
* `defaultContainer`: the container that `kubectl logs`, `kubectl exec` and
  `kubectl attach` use without `-c`, in the
  `kubectl.kubernetes.io/default-container` annotation of the pod. The default
  is `app`, also in `php-fpm-nginx`. When you rename `app`, change it too.
  Each `extraDeployments.<name>` can set its own `defaultContainer`, one of its
  `containers`. It has no default: without it, that pod has no annotation.
  * `helm template` and `helm install` fail when `defaultContainer` is not one
    of the `containers` of the pod. `helm lint`, and so `make lint`, does not
    detect it: Helm 3 and Helm 4 log the `fail` of a template as INFO, and the
    lint passes.
  * The same annotation in `podAnnotations` takes precedence, but the chart
    still checks `defaultContainer`. When you write the annotation with another
    container, set `defaultContainer: ""`. In an extraDeployment, remove its
    `defaultContainer`.

ConfigMaps and Secrets for `config.env` and `config.secretEnv` are named after
the container, so containers with the same name in `containers`, `jobs`,
`cronjobs` and `extraDeployments` share them. The chart fails if two of them
define a different `config.env` or `config.secretEnv`: give them different
names.

For example:

```yaml
containers:
  app:
    image:
      repository: nginx
      pullPolicy: IfNotPresent
      tag: ""

    resources:
      limits:
        memory: 128Mi
      requests:
        cpu: 100m
        memory: 128Mi

    env:
      NAME: John
      LAST_NAME: Doe

    config:
      env:
        MY_AWESOME_ENV_VAR: "my awesome var"
      secretEnv:
        MY_SECRET_ENV_VAR: "supersecret"

    ports:
      - name: http
        containerPort: 8080
        protocol: TCP

    persistence:
      enabled: true
      accessModes:
        - ReadWriteOnce
      resources:
      mountName: data
      mountPath: "/data"

    livenessProbe:
      httpGet:
        path: /
        port: http

    readinessProbe: {}
      httpGet:
        path: /
        port: http

cronjobs:
  cronjob1:
    schedule: "* * * * *"
    containers:
      container1:
        image:
          repository: busybox
        command: ["echo", "Hello from job1 container1"]
      container2:
        image:
          repository: alpine
          tag: latest
          pullPolicy: Always
        command: ["echo", "Hello from job1 container2"]
        env:
          VAR1: "value1"
          VAR2: "value2"
        config:
          env:
            MY_CRONJOB_VAR1: "cronjob_value1"
            MY_CRONJOB_VAR2: "cronjob_value2"
          secretEnv:
            MY_SECRET_CRONJOB_VAR: "secret_cronjob_value1"
        extraEnvFrom:
          - secretRef:
              name: extra-secret
jobs:
  job1:
    annotations:
      sample_1: "some annotation"
      other.annotation: "other value"
    restartPolicy: Always
    containers:
      container1:
        image:
          repository: busybox
        command: ["echo", "Hello from job1 container1"]
      container2:
        image:
          repository: alpine
          tag: latest
          pullPolicy: Always
        command: ["echo", "Hello from job1 container2"]
        env:
          VAR1: "value1"
          VAR2: "value2"
        config:
          env:
            MY_VAR1: "value1"
            MY_VAR2: "value2"
          secretEnv:
            MY_SECRET_VAR: "secret_value1"
        extraEnvFrom:
          - secretRef:
              name: extra-secret
extraDeployments:
  deployment-two:
    imagePullSecrets:
      - name: mysecret
    containers:
      container1:
        image:
          repository: nginx
        command: ["nginx", "-g", "daemon off;"]
        persistence:
          data-extra-deployment:
            accessModes:
              - ReadOnlyMany
            annotations:
              example.com/e-deploy-annotation: "other annotation for extra deployment"
            storageClassName: "storageclass"
            resources:
              requests:
                storage: 25Gi
            mountPath: "/data"
          existingData:
            mountPath: "/existing-data"
            existingClaim: "my-existing-pvc"
        extraVolumeMounts:
          - name: my-extra-volume
            mountPath: /my/extra/path
            readOnly: true
    extraVolumes:
      - name: my-extra-volume
        emptyDir: {}
```

### PHP-FPM with nginx

[`php-fpm-nginx`](./php-fpm-nginx) uses the same templates as
`multiple-containers`, with an `app` container for php-fpm and an `nginx`
container in the same pod. The starter does not ship an nginx configuration, so
both images are the project's own:

* The nginx image must forward PHP requests to php-fpm on `127.0.0.1:9000` and
  serve `/ngx-health` for its probes.
* The php-fpm image must install
  [php-fpm-healthcheck](https://github.com/renatomefi/php-fpm-healthcheck) and
  enable `pm.status_path`.

The probes in `values.yaml` are examples: rewrite them for each chart.

## Security defaults

The charts that the three starters create meet the
[PodSecurity `restricted` profile](https://kubernetes.io/docs/concepts/security/pod-security-standards/#restricted)
with their default values:

| Setting | Default | Values in `single-container` | Values in `multiple-containers` and `php-fpm-nginx` |
|---|---|---|---|
| Pod `securityContext` | `runAsNonRoot: true`, `seccompProfile.type: RuntimeDefault` | `podSecurityContext` | `podSecurityContext` |
| Container `securityContext` | `allowPrivilegeEscalation: false`, `readOnlyRootFilesystem: true`, `capabilities.drop: [ALL]` | `securityContext` | `containerSecurityContext` |
| Writable `/tmp` | an `emptyDir` mounted on `/tmp` | `tmpVolume` | `tmpVolume` |
| Service account token | not mounted | `serviceAccount.automount` | `serviceAccount.automount` |

In `multiple-containers` and `php-fpm-nginx`, the defaults apply to every
container: `containers`, `initContainers`, `jobs`, `cronjobs` and
`extraDeployments`.

* The `securityContext` of a container overrides `containerSecurityContext` key
  by key. For example, `readOnlyRootFilesystem: false` keeps the other defaults.
* The `podSecurityContext` of a job, cronjob or extraDeployment overrides
  `podSecurityContext` key by key. For example, `fsGroup: 2000` keeps
  `runAsNonRoot` and `seccompProfile`.
* `initContainers` are copied as is. They get `containerSecurityContext` key by
  key and the `/tmp` mount.

The key-by-key override applies only to the first-level keys. A nested key
replaces the default value as a whole. For example, this container loses
`drop: [ALL]`, and the pod no longer meets the `restricted` profile:

```yaml
containers:
  app:
    securityContext:
      capabilities:
        add: [NET_BIND_SERVICE]
```

Write the complete value of the nested key:

```yaml
containers:
  app:
    securityContext:
      capabilities:
        drop: [ALL]
        add: [NET_BIND_SERVICE]
```

The same applies to `seccompProfile` in the `podSecurityContext` of a job,
cronjob or extraDeployment. This limit does not apply when you change
`containerSecurityContext`, `podSecurityContext` or, in `single-container`,
`securityContext` in your values file: Helm merges nested keys with the
defaults.

The `/tmp` volume:

* The chart does not add its `/tmp` mount to a container that already mounts a
  volume on `/tmp` with `persistence`, `extraVolumeMounts` or, for
  `initContainers`, `volumeMounts`.
* The volume name `tmp` is reserved. The chart fails when `persistence` or
  `extraVolumes` use it in a pod that gets the `/tmp` mount. Rename the volume,
  or set `tmpVolume.enabled` to `false`.

The starters do not set `runAsUser`: the image sets the user. Set `runAsUser`
only when the `USER` of the image is a name instead of a number. The kubelet
can only check that a numeric user is not root.

> [!WARNING]
> With these defaults, a container does not start when its image runs as root.
> A container that writes outside `/tmp` fails, because the root filesystem is
> read-only. Fix the image: set a numeric non-root `USER`, and write only to
> `/tmp` or to a mounted volume. If you cannot fix the image, change the values
> of that container and write down why.

The starters do not set resources: `resources` is empty in every container,
the `nginx` sidecar included. A memory limit that does not match the
application ends in `OOMKilled`, and copied values pass an audit that only
checks that the values exist. Set `resources` in each container,
initContainer, job, cronjob and extraDeployment:

* Set the CPU and memory `requests` and the memory `limits`. The CPU request
  gives each container its share of the CPU when the node is full.
* A CPU limit is optional. The kernel throttles a container that uses its CPU
  quota, even when the node has free CPU. If you set a CPU limit, write down
  why, size it for the bursts of the application and not for the average, and
  keep the threads of the runtime under it. With `worker_processes auto`, nginx
  starts one worker per CPU of the node, not of the limit.
* A container uses only its own `resources`. It does not get the values of
  another container.
* To give default values to the pods of a namespace, use a `LimitRange`, not
  the chart. A default CPU limit in the `LimitRange` also applies to the
  `nginx` sidecar.
* `autoscaling` needs `requests` in every container of the pod, from the values
  or from a `LimitRange`. Without them, the HorizontalPodAutoscaler does not
  scale.
* To give the same values to many containers, use a YAML anchor in the values
  file:

```yaml
cronjobs:
  cleanup:
    containers:
      cleanup:
        resources: &smallResources
          requests:
            cpu: 50m
            memory: 64Mi
          limits:
            memory: 64Mi
  report:
    containers:
      report:
        resources: *smallResources
```

The default images are examples with a pinned tag, so the chart starts with the
default values. Replace them with the application image:

* `single-container`: `nginxinc/nginx-unprivileged`. It runs as a non-root user
  and listens on 8080, the `containerPort` in `values.yaml`.
* `multiple-containers`: `registry.k8s.io/pause` for the `app` container. It
  runs as a non-root user, opens no port and only waits. The `nginx` sidecar
  already listens on 8080, so a second nginx in the same pod cannot start.
* `php-fpm-nginx`: the images of the project (see above).

`image.tag` is the tag of the example image, not the `appVersion`. When you
change `image.repository`, change `image.tag` too, or set it to `""` to use the
`appVersion` of `Chart.yaml`. In `multiple-containers`, a container that sets
only `image.repository` also gets `image.tag`.

`helm create -p` does not copy the `Chart.yaml` of the starter: the new chart
has `appVersion: 0.1.0`. Set the `appVersion` before you use it as the tag.

The helm test pod (`templates/tests/test-connection.yaml`) also meets the
`restricted` profile. It runs `busybox` as user `65534`, because the `busybox`
image runs as root.

## Values schema

Each starter has a `values.schema.json`, generated with
[helm-schema](https://github.com/dadav/helm-schema) from the `@schema`
annotations and the defaults of its `values.yaml`. `helm create -p` copies the
schema to the new chart. Helm validates the values against it in
`helm install`, `helm upgrade`, `helm template` and `helm lint`, and
helm-unittest validates the values of each test. A value with a wrong type, or
a key that the chart does not know, fails before Helm renders the templates:

```console
$ helm lint my-chart --set containers.app.extraEnvFrom[0].secretRef.name=x
[ERROR] values.yaml: - at '/containers/app/extraEnvFrom': got array, want string
```

When you change `values.yaml`, regenerate the schema and commit both files.
Use helm-schema `0.24.0`, the version of the CI, with the same flags:

```sh
# In this repository: the three starters
make schema

# In a chart created from a starter
helm-schema --append-newline --skip-auto-generation required --chart-search-root my-chart
```

`make schema` uses the `helm-schema` binary, or the
`ghcr.io/dadav/helm-schema` image when the binary is not installed. With
rootless podman, add `DOCKER_USER_FLAGS="--userns=keep-id --user $(id -u):$(id -g)"`.

The schema does not set `required`: Helm validates the values after it merges
them with the defaults, so a key is missing only when you set it to `null` to
remove it. The image tags are strings: in `--set`, a tag with only digits is a
number, so use `--set-string image.tag=...`.

The CI runs `make schema-check`: it fails when a `values.schema.json` is
missing or differs from the one that its `values.yaml` generates.

Annotate a key with `@schema` when the inferred schema is not correct:

* A map that the user fills, like `env` or `annotations`:
  `type: object` and `additionalProperties: true`. An annotation replaces the
  inferred type: always write `type`.
* A Kubernetes object that the chart copies as is, like `podSecurityContext` or
  a probe: `type: object`, `additionalProperties: true` and `properties: {}`.
  Kubernetes validates its fields.
* A list with a default element, like `ports`: `type: array` and
  `items: {type: object}`.
  Without it, the schema accepts only the fields of the default element.
* A container that the chart adds with the same fields as `app`: in
  `multiple-containers` and `php-fpm-nginx`, the extra containers of
  `containers`, `jobs`, `cronjobs` and `extraDeployments` use
  `$ref: "#/properties/containers/properties/app"`. They are rendered with the
  same template, so they have the same fields and the same types. If you
  rename the `app` container, change the `$ref` of `containers`, `jobs`,
  `cronjobs` and `extraDeployments` too, and the one of the commented `jobs`
  example in `values.yaml`. Otherwise helm-schema fails with
  `json-pointer ... /containers/properties/app not found`. Change
  `defaultContainer` too: otherwise `helm template` and `helm install` fail
  with `defaultContainer "app" must be one of the containers`. `helm lint`
  does not detect it.

## Helm docs

Default values are written using [helm-docs](https://github.com/norwoodj/helm-docs) format. We also provide GH Actions for:

* Check that each `values.schema.json` matches its `values.yaml`, using
  [helm-schema](https://github.com/dadav/helm-schema)
* Lint charts using [helm chart testing](https://github.com/helm/chart-testing)
* Unit test helm charts using [helm unittest plugin](https://github.com/helm-unittest/helm-unittest)

`make lint` uses the `ct` binary, or the
`quay.io/helmpack/chart-testing` image when `ct` is not installed. The CI uses
the `ct` binary with Helm `v4.3.3`. The image brings its own Helm, which is
Helm 3 (`v3.16.4` in `v3.15.0`): `make lint` with the image does not test the
charts with Helm 4. To lint with Helm 4, install `ct` and run `make lint`
again.

# TODO

* [ ] single container don't implement jobs nor cronjob templates. Single container was created with SPA applications in mind
* [ ] Implement gateway API templates?
