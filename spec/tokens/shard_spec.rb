# frozen_string_literal: true

require "spec_helper"

RSpec.describe Magic::Tokens::Shard do
  include_context "two player game"

  let!(:shard) do
    ResolvePermanent("Grizzly Bears", owner: p1).create_token(token: described_class)
    game.settle!
    p1.permanents.by_name("Shard").first
  end

  it "is an enchantment Shard token" do
    expect(shard).to be_token
    expect(shard.type?("Enchantment")).to eq(true)
    expect(shard.type?("Shard")).to eq(true)
  end

  it "{2}, sacrifice it: scry 1, then draw a card" do
    top = Card("Island", owner: p1)
    p1.library.add(top)
    p1.add_mana(blue: 2)
    p1.activate_ability(ability: shard.activated_abilities.first) { _1.pay_mana(generic: { blue: 2 }) }
    game.stack.resolve!

    expect(game.choices.last).to be_a(Magic::Choice::Scry)
    expect(p1.hand.cards).not_to include(top)
    game.resolve_choice!(top: [], bottom: [top])

    expect(p1.library.last).to eq(top)
    expect(p1.hand.count).to eq(8)
    expect(p1.permanents.by_name("Shard")).to be_empty
  end
end
