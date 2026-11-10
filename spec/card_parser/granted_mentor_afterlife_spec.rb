# frozen_string_literal: true

require "spec_helper"

RSpec.describe "Auras granting mentor and afterlife 1" do
  include_context "two player game"

  before do
    unless Magic::Cards.const_defined?(:ParsedMentorAura)
      text = "Parsed Mentor Aura {1}{W}\nEnchantment — Aura\nEnchant creature\n" \
             "Enchanted creature gets +2/+2 and has mentor.\n"
      TOPLEVEL_BINDING.eval(Magic::CardGenerator.generate(Magic::CardParser.parse(text)))
    end
    go_to_main_phase!
  end

  let!(:host) { ResolvePermanent("Grizzly Bears", owner: p1) }
  let!(:weak) { ResolvePermanent("Birds Of Paradise", owner: p1) }

  def enchant_host
    aura = Card("Parsed Mentor Aura", owner: p1)
    p1.hand.add(aura)
    p1.add_mana(white: 2)
    p1.cast(card: aura) { |a| a.pay_mana(white: 1, generic: { white: 1 }).targeting(host) }
    game.stack.resolve!
    game.settle!
  end

  def attack_with(*attackers)
    skip_to_combat!
    current_turn.declare_attackers!
    attackers.each { current_turn.declare_attacker(_1, target: p2) }
    current_turn.attackers_declared!
    game.settle!
    game.stack.resolve!
    game.settle!
    game.tick!
  end

  it "gives the enchanted creature mentor" do
    enchant_host

    expect(host.has_keyword?(:mentor)).to be(true)
    expect(host.power).to eq(4)
  end

  it "mentors a weaker attacker when the enchanted creature attacks" do
    enchant_host
    attack_with(host, weak)

    expect(weak.power).to eq(1)
  end
end
