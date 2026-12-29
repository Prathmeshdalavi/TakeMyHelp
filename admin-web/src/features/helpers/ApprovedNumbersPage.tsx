import { useQuery } from "@tanstack/react-query";
import { Alert, Form, Input, Table, Tag } from "antd";
import { api } from "@/api/client";
import { ConfirmButton } from "@/components/Confirm";
import { FormModal } from "@/components/FormModal";
import { Load, Page } from "@/components/Page";
import { useCan } from "@/features/auth/permissions";
import { useAction } from "@/hooks/useAction";
import { when } from "@/lib/format";

interface Entry {
  phone: string;
  name: string | null;
  note: string | null;
  addedAt: string;
  usedAt: string | null;
}

/** Only these numbers can sign up in the worker app. Workers who already joined are not affected. */
export function ApprovedNumbersPage() {
  const can = useCan();
  const canChange = can("experts:write");
  const list = useQuery({
    queryKey: ["approved-numbers"],
    queryFn: () => api.get<Entry[]>("/admin/expert-whitelist"),
  });
  const add = useAction(
    (body: { phone: string; name?: string; note?: string }) => api.post("/admin/expert-whitelist", body),
    { success: "Number approved", invalidate: ["approved-numbers"] },
  );
  const remove = useAction((phone: string) => api.delete(`/admin/expert-whitelist/${phone}`), {
    success: "Number removed",
    invalidate: ["approved-numbers"],
  });

  return (
    <Page
      title="Approved worker numbers"
      actions={
        canChange && (
          <FormModal<{ phone: string; name?: string; note?: string }>
            trigger="Approve a number"
            title="Approve a worker's number"
            okText="Approve"
            buttonProps={{ type: "primary" }}
            note={
              <Alert
                type="info"
                showIcon
                className="gap-bottom"
                title="The worker can then sign up in the worker app with this number and fill in their own details."
              />
            }
            onSubmit={(v) => add.mutateAsync(v)}
          >
            <Form.Item
              name="phone"
              label="Mobile number"
              rules={[{ required: true, pattern: /^[6-9]\d{9}$/, message: "10 digit mobile number" }]}
            >
              <Input inputMode="numeric" maxLength={10} autoComplete="off" />
            </Form.Item>
            <Form.Item name="name" label="Name (optional)" rules={[{ max: 60 }]}>
              <Input autoComplete="off" />
            </Form.Item>
            <Form.Item name="note" label="Note (optional)" rules={[{ max: 200 }]}>
              <Input.TextArea rows={2} />
            </Form.Item>
          </FormModal>
        )
      }
    >
      <Load query={list} empty="No numbers approved yet. Approve a number so a worker can sign up.">
        {(rows) => (
          <Table<Entry>
            size="small"
            rowKey="phone"
            pagination={{ pageSize: 25, hideOnSinglePage: true }}
            dataSource={rows}
            columns={[
              { title: "Mobile number", dataIndex: "phone" },
              { title: "Name", dataIndex: "name", render: (v: string | null) => v ?? "—" },
              { title: "Note", dataIndex: "note", render: (v: string | null) => v ?? "—" },
              { title: "Approved on", dataIndex: "addedAt", render: (v: string) => when(v) },
              {
                title: "Status",
                dataIndex: "usedAt",
                render: (v: string | null) => (v ? <Tag color="green">Signed up</Tag> : <Tag>Waiting</Tag>),
              },
              ...(canChange
                ? [
                    {
                      title: "",
                      key: "actions",
                      render: (_: unknown, row: Entry) => (
                        <ConfirmButton
                          size="small"
                          danger
                          title={`Remove ${row.phone}? They will not be able to sign up.`}
                          onConfirm={() => remove.mutateAsync(row.phone)}
                        >
                          Remove
                        </ConfirmButton>
                      ),
                    },
                  ]
                : []),
            ]}
          />
        )}
      </Load>
    </Page>
  );
}
