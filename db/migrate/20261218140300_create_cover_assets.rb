class CreateCoverAssets < ActiveRecord::Migration[8.1]
  def change
    create_table :cover_assets do |t|
      t.references :book, null: false, foreign_key: true, index: { unique: true }
      t.string :kind, null: false
      t.integer :width, null: false
      t.integer :height, null: false
      t.boolean :public, null: false, default: false
      t.string :attribution
      t.timestamps
    end
  end
end
