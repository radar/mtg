# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Counter all spells your opponents control and all abilities your opponents control" do
  include_context "two player game"

  let(:text) do
    "Parsed Elendra Reply {2}{U}{U}\nInstant\n" \
      "Counter all spells your opponents control and all abilities your opponents control. " \
      "Create a 1/1 blue and black Faerie creature token with flying for each spell and ability countered this way.\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedElendraReply)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let(:reply) { Card("Parsed Elendra Reply", owner: p1) }

  def faeries = p1.creatures.select(&:token?)

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "counters each opponent spell and ability and makes a Faerie for each" do
    shock = Card("Shock", owner: p2)
    p2.hand.add(shock)
    p2.add_mana(red: 1)
    p2.cast(card: shock) do
      _1.pay_mana(red: 1)
      _1.targeting(p1)
    end
    cur = ResolvePermanent("Igneous Cur", owner: p2, settle: false)
    p2.add_mana(red: 2)
    p2.activate_ability(ability: cur.activated_abilities.first) { _1.pay_mana(generic: { red: 1 }, red: 1) }

    p1.add_mana(blue: 4)
    p1.cast(card: reply) { _1.auto_pay_mana }
    game.stack.resolve!
    game.tick!

    expect(shock.zone).to be_graveyard
    expect(p1.life).to eq(20)
    expect(cur.power).to eq(1)
    expect(faeries.count).to eq(2)
    expect(faeries.first.colors).to contain_exactly(:blue, :black)
    expect(faeries.first).to be_flying
  end

  it "doesn't counter your own spells" do
    shock = Card("Shock", owner: p1)
    p1.hand.add(shock)
    p1.add_mana(red: 1)
    p1.cast(card: shock) do
      _1.pay_mana(red: 1)
      _1.targeting(p2)
    end

    p1.add_mana(blue: 4)
    p1.cast(card: reply) { _1.auto_pay_mana }
    game.stack.resolve!

    expect(p2.life).to eq(18)
    expect(faeries).to be_empty
  end
end
