# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"{G}: Exile target card from a graveyard. If it was a creature card, put a +1/+1 counter on ~ and you gain 1 life.\"" do
  include_context "two player game"

  let(:text) do
    "Parsed Scavenger {1}{G}\nCreature — Ooze\n{G}: Exile target card from a graveyard. If it was a creature card, put a +1/+1 counter on this creature and you gain 1 life.\n2/2\n"
  end

  before do
    unless Magic::Cards.const_defined?(:ParsedScavenger)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
  end

  let!(:ooze) { ResolvePermanent("Parsed Scavenger", owner: p1) }

  def scavenge(card)
    p1.add_mana(green: 1)
    p1.activate_ability(ability: ooze.activated_abilities.first) { _1.pay_mana(green: 1).targeting(card) }
    game.stack.resolve!
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "exiles a creature card from an opponent's graveyard, grows and gains 1 life" do
    bears = Card("Grizzly Bears", owner: p2)
    p2.graveyard.add(bears)
    scavenge(bears)

    expect(game.exile.cards).to include(bears)
    expect(ooze.counters.of_type(Magic::Counters::Plus1Plus1).count).to eq(1)
    expect([ooze.power, ooze.toughness]).to eq([3, 3])
    expect(p1.life).to eq(21)
  end

  it "only exiles a noncreature card" do
    island = Card("Island", owner: p2)
    p2.graveyard.add(island)
    scavenge(island)

    expect(game.exile.cards).to include(island)
    expect(ooze.counters.count).to eq(0)
    expect(p1.life).to eq(20)
  end
end
