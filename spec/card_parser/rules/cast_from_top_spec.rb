# frozen_string_literal: true

require "spec_helper"

RSpec.describe "\"You may cast creature spells from the top of your library.\"" do
  include_context "two player game"

  let(:text) { "Parsed Top Caster {1}{G}\nCreature — Elf\nYou may cast creature spells from the top of your library.\n1/1\n" }

  before do
    unless Magic::Cards.const_defined?(:ParsedTopCaster)
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
    ResolvePermanent("Parsed Top Caster", owner: p1)
  end

  it "is supported" do
    expect(Magic::CardParser::Coverage.check(text)).to be_supported
  end

  it "allows casting a creature on top of your library" do
    creature = Card("Grizzly Bears", owner: p1)
    p1.library.add(creature, 0)
    p1.add_mana(generic: 1, green: 1)

    expect(p1.prepare_cast(card: creature).can_perform?).to be(true)
  end

  it "does not allow casting a noncreature on top" do
    spell = Card("Lightning Bolt", owner: p1)
    p1.library.add(spell, 0)
    p1.add_mana(red: 1)

    expect(p1.prepare_cast(card: spell).can_perform?).to be(false)
  end

  it "does not let the opponent cast from their library" do
    creature = Card("Grizzly Bears", owner: p2)
    p2.library.add(creature, 0)
    p2.add_mana(generic: 1, green: 1)

    expect(p2.prepare_cast(card: creature).can_perform?).to be(false)
  end
end
